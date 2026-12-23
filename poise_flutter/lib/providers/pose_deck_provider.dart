import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/pose_ml_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import 'pose_templates_provider.dart';

enum DeckPoseStatus {
  pending,
  wishlisted,
  rejected,
  recreateSelected,
  recreated,
}

enum DeckPoseSource { local, community }

/// Unified pose card item used across the swipe Feed, Wishlist, Detail,
/// Import Library, and in-app Live Pose Matcher Camera.
class DeckPoseItem {
  const DeckPoseItem({
    required this.id,
    required this.source,
    required this.status,
    required this.importedAt,
    required this.lastActionAt,
    required this.queuePosition,
    required this.aspectRatio,
    this.templateId,
    this.imageUrl,
    this.localBytes,
    this.localFilePath,
    this.anglesJson,
    this.category,
    this.sourceType = 'local',
    this.sourceId,
    this.boardId,
    this.imageKey,
  });

  final String id;
  final DeckPoseSource source;
  final DeckPoseStatus status;
  final DateTime importedAt;
  final DateTime lastActionAt;
  final int queuePosition;
  final double aspectRatio;

  /// Populated when backed by a Serverpod `PoseTemplate`.
  final int? templateId;

  /// Remote URL or `builtin://` silhouette identifier.
  final String? imageUrl;

  /// Raw bytes when imported from local device storage.
  final Uint8List? localBytes;

  /// Local file path (Android/iOS) used for ML Kit accurate pose extraction.
  final String? localFilePath;

  /// Precomputed or extracted JSON map of the 8 tracked joint angles.
  final String? anglesJson;

  /// Sync origin: `local` (device import), `pinterest` (public board RSS
  /// sync), or `community` (Serverpod template). Persisted alongside the
  /// legacy [source] enum, which still drives sourceLabel rendering.
  final String sourceType;

  /// Stable external id: Pinterest pin id, template id as string, or the
  /// local item id. Pinterest dedup keys on (sourceType, sourceId) so a
  /// rejected or wishlisted pin is never resurfaced by a later sync.
  final String? sourceId;

  /// Linked Pinterest board id (`username/board-slug`), if any.
  final String? boardId;

  /// Stable pinimg filename hash for dedup across RSS token ids and
  /// web numeric ids (same image, different pin namespaces).
  final String? imageKey;

  final String? category;

  String get sourceLabel => source == DeckPoseSource.community
      ? 'Community template'
      : 'Local import';

  String get statusLabel => switch (status) {
    DeckPoseStatus.pending => 'pending',
    DeckPoseStatus.wishlisted => 'wishlisted',
    DeckPoseStatus.rejected => 'rejected',
    DeckPoseStatus.recreateSelected => 'recreate_selected',
    DeckPoseStatus.recreated => 'recreated',
  };

  Map<String, dynamic> toJson() => {
    'id': id,
    'source': source.name,
    'status': status.name,
    'importedAt': importedAt.toIso8601String(),
    'lastActionAt': lastActionAt.toIso8601String(),
    'queuePosition': queuePosition,
    'aspectRatio': aspectRatio,
    'templateId': templateId,
    'imageUrl': imageUrl,
    'localFilePath': localFilePath,
    'anglesJson': anglesJson,
    'category': category,
    'sourceType': sourceType,
    'sourceId': sourceId,
    'boardId': boardId,
    'imageKey': imageKey,
  };

  factory DeckPoseItem.fromJson(Map<String, dynamic> json) {
    DeckPoseStatus parseStatus(String? v) => DeckPoseStatus.values
        .firstWhere((s) => s.name == v, orElse: () => DeckPoseStatus.pending);
    DeckPoseSource parseSource(String? v) => DeckPoseSource.values
        .firstWhere((s) => s.name == v, orElse: () => DeckPoseSource.local);
    DateTime parseDate(Object? v, DateTime fallback) =>
        v is String ? (DateTime.tryParse(v) ?? fallback) : fallback;
    final now = DateTime.now();
    return DeckPoseItem(
      id: json['id'] as String? ?? 'restored_${now.microsecondsSinceEpoch}',
      source: parseSource(json['source'] as String?),
      status: parseStatus(json['status'] as String?),
      importedAt: parseDate(json['importedAt'], now),
      lastActionAt: parseDate(json['lastActionAt'], now),
      queuePosition: (json['queuePosition'] as num?)?.toInt() ?? 0,
      aspectRatio: (json['aspectRatio'] as num?)?.toDouble() ?? 0.80,
      templateId: (json['templateId'] as num?)?.toInt(),
      imageUrl: json['imageUrl'] as String?,
      localFilePath: json['localFilePath'] as String?,
      anglesJson: json['anglesJson'] as String?,
      category: json['category'] as String?,
      // Backward compatible: pre-sync stored items have no sourceType.
      sourceType:
          json['sourceType'] as String? ??
          (parseSource(json['source'] as String?) == DeckPoseSource.community
              ? 'community'
              : 'local'),
      sourceId:
          json['sourceId'] as String? ??
          (json['templateId'] as num?)?.toInt().toString() ??
          json['id'] as String?,
      boardId: json['boardId'] as String?,
      imageKey: json['imageKey'] as String?,
    );
  }

  DeckPoseItem copyWith({
    DeckPoseStatus? status,
    DateTime? lastActionAt,
    int? queuePosition,
    String? anglesJson,
  }) {
    return DeckPoseItem(
      id: id,
      source: source,
      status: status ?? this.status,
      importedAt: importedAt,
      lastActionAt: lastActionAt ?? this.lastActionAt,
      queuePosition: queuePosition ?? this.queuePosition,
      aspectRatio: aspectRatio,
      templateId: templateId,
      imageUrl: imageUrl,
      localBytes: localBytes,
      localFilePath: localFilePath,
      anglesJson: anglesJson ?? this.anglesJson,
      category: category,
      sourceType: sourceType,
      sourceId: sourceId,
      boardId: boardId,
      imageKey: imageKey,
    );
  }
}

class UndoSnapshot {
  const UndoSnapshot({required this.message, required this.previousItem});

  final String message;
  final DeckPoseItem previousItem;
}

class PoseDeckState {
  const PoseDeckState({
    this.items = const [],
    this.defaultOpacity = 0.50,
    this.showOnboarding = true,
    this.undo,
  });

  final List<DeckPoseItem> items;
  final double defaultOpacity;
  final bool showOnboarding;
  final UndoSnapshot? undo;

  List<DeckPoseItem> get pending {
    final list = items
        .where((i) => i.status == DeckPoseStatus.pending)
        .toList();
    list.sort((a, b) => a.queuePosition.compareTo(b.queuePosition));
    return list;
  }

  List<DeckPoseItem> get wishlisted =>
      items.where((i) => i.status == DeckPoseStatus.wishlisted).toList();

  List<DeckPoseItem> get rejected =>
      items.where((i) => i.status == DeckPoseStatus.rejected).toList();

  int poseNumberFor(DeckPoseItem item) {
    final index = items.indexWhere((i) => i.id == item.id);
    return index >= 0 ? index + 1 : item.queuePosition + 1;
  }

  PoseDeckState copyWith({
    List<DeckPoseItem>? items,
    double? defaultOpacity,
    bool? showOnboarding,
    UndoSnapshot? undo,
    bool clearUndo = false,
  }) {
    return PoseDeckState(
      items: items ?? this.items,
      defaultOpacity: defaultOpacity ?? this.defaultOpacity,
      showOnboarding: showOnboarding ?? this.showOnboarding,
      undo: clearUndo ? null : (undo ?? this.undo),
    );
  }
}

final poseDeckProvider = NotifierProvider<PoseDeckNotifier, PoseDeckState>(
  PoseDeckNotifier.new,
);

class PoseDeckNotifier extends Notifier<PoseDeckState> {
  final _random = Random();

  @override
  PoseDeckState build() {
    // Sync Serverpod community templates automatically whenever they load,
    // preserving existing local imports and user reject/wishlist decisions.
    ref.listen<AsyncValue<List<PoseTemplate>>>(poseTemplatesProvider, (
      _,
      next,
    ) {
      next.whenData(mergeTemplates);
    });

    final initialTemplates = ref.read(poseTemplatesProvider).value;
    final seededItems = initialTemplates != null
        ? _itemsFromTemplates(initialTemplates)
        : const <DeckPoseItem>[];

    final initial = PoseDeckState(
      items: seededItems,
      defaultOpacity: 0.50,
      showOnboarding: true,
    );
    // Restore the local library (metadata + copied files) from disk.
    unawaited(_loadPersisted());
    return initial;
  }

  static const _prefsKey = 'poise_deck_v1';

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawItems = (decoded['items'] as List?) ?? const [];
      final items = <DeckPoseItem>[];
      for (final entry in rawItems) {
        if (entry is! Map<String, dynamic>) continue;
        final item = DeckPoseItem.fromJson(entry);
        if (item.source == DeckPoseSource.local &&
            item.localFilePath != null &&
            !File(item.localFilePath!).existsSync()) {
          continue;
        }
        items.add(item);
      }
      state = PoseDeckState(
        items: items,
        defaultOpacity: (decoded['defaultOpacity'] as num?)?.toDouble() ?? 0.50,
        showOnboarding: decoded['showOnboarding'] as bool? ?? items.isEmpty,
      );
    } catch (_) {
      // Corrupt/absent prefs: keep the seeded in-memory state.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'items': state.items.map((i) => i.toJson()).toList(),
          'defaultOpacity': state.defaultOpacity,
          'showOnboarding': state.showOnboarding,
        }),
      );
    } catch (_) {
      // Persistence is best-effort for this test build.
    }
  }

  void dismissOnboarding() {
    state = state.copyWith(showOnboarding: false);
    unawaited(_persist());
  }

  void setDefaultOpacity(double value) {
    state = state.copyWith(defaultOpacity: value.clamp(0.05, 0.95));
    unawaited(_persist());
  }

  void mergeTemplates(List<PoseTemplate> templates) {
    final existingById = {for (final item in state.items) item.id: item};
    var nextPos =
        state.items.fold<int>(
          -1,
          (maxPos, item) =>
              item.queuePosition > maxPos ? item.queuePosition : maxPos,
        ) +
        1;

    final added = <DeckPoseItem>[];
    for (final template in templates) {
      final id = 'tpl_${template.id ?? template.imageUrl.hashCode}';
      if (existingById.containsKey(id)) continue;
      added.add(
        DeckPoseItem(
          id: id,
          source: DeckPoseSource.community,
          status: DeckPoseStatus.pending,
          importedAt: template.createdAt,
          lastActionAt: template.createdAt,
          queuePosition: nextPos++,
          aspectRatio: 0.80,
          templateId: template.id,
          imageUrl: template.imageUrl,
          anglesJson: template.anglesJson,
          category: template.category,
          sourceType: 'community',
        ),
      );
    }

    if (added.isNotEmpty) {
      state = state.copyWith(items: [...state.items, ...added]);
      unawaited(_persist());
    }
  }

  List<DeckPoseItem> addLocalImages(
    List<({String? path, double aspectRatio, String? anglesJson})> picks,
  ) {
    if (picks.isEmpty) return const [];

    final now = DateTime.now();
    var nextPos =
        state.items.fold<int>(
          -1,
          (maxPos, item) =>
              item.queuePosition > maxPos ? item.queuePosition : maxPos,
        ) +
        1;

    final newItems = <DeckPoseItem>[];
    // Insert newly imported photos at the front so users immediately see them.
    for (var i = 0; i < picks.length; i++) {
      final pick = picks[i];
      final id = 'loc_${now.microsecondsSinceEpoch}_$i';
      newItems.add(
        DeckPoseItem(
          id: id,
          source: DeckPoseSource.local,
          status: DeckPoseStatus.pending,
          importedAt: now,
          lastActionAt: now,
          queuePosition: i - picks.length, // front of active queue
          aspectRatio: pick.aspectRatio.isFinite && pick.aspectRatio > 0
              ? pick.aspectRatio
              : 0.80,
          // File-backed only: raw bytes are never retained in memory.
          localFilePath: pick.path,
          anglesJson: pick.anglesJson,
          category: 'Local',
          sourceType: 'local',
        ),
      );
      nextPos++;
    }

    // Re-normalize existing queue positions after the newly imported items.
    final shiftedExisting = state.items
        .map(
          (item) => item.copyWith(queuePosition: item.queuePosition + nextPos),
        )
        .toList();

    state = state.copyWith(
      items: [...newItems, ...shiftedExisting],
      showOnboarding: false,
    );
    unawaited(_persist());
    return newItems;
  }

  /// Extracts ML Kit angles for [items] in the background, one at a
  /// time with a per-image timeout, updating each item in place via
  /// [updateExtractedAngles]. Import/sync never wait on this: poses
  /// are swipeable immediately with `anglesJson: null`, and the
  /// camera screen extracts on demand when opened.
  void scheduleAngleExtraction(List<DeckPoseItem> items) {
    unawaited(() async {
      for (final item in items) {
        final path = item.localFilePath;
        if (path == null || path.isEmpty) continue;
        try {
          final json = await PoseMlService.extractAnglesOrNullFromFile(path)
              .timeout(const Duration(seconds: 8), onTimeout: () => null);
          if (json != null) updateExtractedAngles(item.id, json);
        } catch (_) {
          // Leave anglesJson null; visual overlay still works.
        }
      }
    }());
  }

  /// Inserts freshly synced Pinterest pins right after the currently
  /// visible card so the card under the user's finger never changes.
  /// Dedup is absolute: any pin id already in the deck (any status,
  /// including rejected/wishlisted) is skipped entirely.
  /// Returns the number of pins actually inserted.
  List<DeckPoseItem> insertPinterestPins(List<DeckPoseItem> pins) {
    if (pins.isEmpty) return const [];
    final existingIds = <String>{
      for (final i in state.items)
        if (i.sourceType == 'pinterest' && i.sourceId != null) i.sourceId!,
    };
    final existingKeys = <String>{
      for (final i in state.items)
        if (i.sourceType == 'pinterest' && i.imageKey != null) i.imageKey!,
    };
    final fresh = [
      for (final p in pins)
        if ((p.sourceId == null || !existingIds.contains(p.sourceId)) &&
            (p.imageKey == null || !existingKeys.contains(p.imageKey)))
          p,
    ];
    if (fresh.isEmpty) return const [];

    final pendingSorted = state.pending;
    if (pendingSorted.isEmpty) {
      final startPos =
          state.items.fold<int>(
            -1,
            (m, i) => i.queuePosition > m ? i.queuePosition : m,
          ) +
          1;
      final placed = [
        for (var i = 0; i < fresh.length; i++)
          fresh[i].copyWith(queuePosition: startPos + i),
      ];
      state = state.copyWith(items: [...state.items, ...placed]);
      unawaited(_persist());
      return placed;
    }

    final current = pendingSorted.first;
    final shifted = <String, int>{};
    for (final item in pendingSorted.skip(1)) {
      shifted[item.id] = item.queuePosition + fresh.length;
    }
    final placed = [
      for (var i = 0; i < fresh.length; i++)
        fresh[i].copyWith(queuePosition: current.queuePosition + 1 + i),
    ];
    state = state.copyWith(
      items: [
        for (final item in state.items) ...[
          if (shifted.containsKey(item.id))
            item.copyWith(queuePosition: shifted[item.id]),
          if (item.id == current.id) ...[item, ...placed],
          if (!shifted.containsKey(item.id) && item.id != current.id) item,
        ],
      ],
    );
    unawaited(_persist());
    return placed;
  }

  void updateExtractedAngles(String id, String anglesJson) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == id) item.copyWith(anglesJson: anglesJson) else item,
      ],
    );
    unawaited(_persist());
  }

  void reject(String id) {
    _transition(
      id,
      DeckPoseStatus.rejected,
      toastMessage: 'Rejected — out of the active feed',
      undoable: true,
    );
  }

  void wishlist(String id) {
    _transition(
      id,
      DeckPoseStatus.wishlisted,
      toastMessage: 'Saved to Wishlist',
      undoable: true,
    );
  }

  void markRecreateSelected(String id) {
    _transition(id, DeckPoseStatus.recreateSelected);
  }

  void markRecreated(String id) {
    _transition(
      id,
      DeckPoseStatus.recreated,
      toastMessage: 'Marked as recreated',
    );
  }

  void moveBackToFeed(String id) {
    _transition(
      id,
      DeckPoseStatus.pending,
      toastMessage: 'Back in the feed deck',
      undoable: true,
    );
  }

  void undoLast() {
    final snapshot = state.undo;
    if (snapshot == null) return;
    final restored = snapshot.previousItem.copyWith(
      lastActionAt: DateTime.now(),
    );
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == restored.id) restored else item,
      ],
      clearUndo: true,
    );
    unawaited(_persist());
  }

  void dismissToast() {
    state = state.copyWith(clearUndo: true);
  }

  int newShuffledPass() {
    final eligible = state.items
        .where(
          (i) =>
              i.status == DeckPoseStatus.recreated ||
              i.status == DeckPoseStatus.recreateSelected,
        )
        .toList();
    if (eligible.isEmpty) return 0;

    eligible.shuffle(_random);
    // Append after the live pending queue instead of renumbering from
    // 0, so reshuffled poses can never collide with pending positions.
    final startPos =
        state.pending.fold<int>(
          -1,
          (m, i) => i.queuePosition > m ? i.queuePosition : m,
        ) +
        1;
    final newPositions = <String, int>{
      for (var i = 0; i < eligible.length; i++) eligible[i].id: startPos + i,
    };

    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (newPositions.containsKey(item.id))
            item.copyWith(
              status: DeckPoseStatus.pending,
              queuePosition: newPositions[item.id],
              lastActionAt: DateTime.now(),
            )
          else
            item,
      ],
    );
    unawaited(_persist());
    return eligible.length;
  }

  int restoreRejected() {
    final rejected = state.rejected;
    if (rejected.isEmpty) return 0;

    final startPos =
        state.items.fold<int>(
          -1,
          (m, i) => i.queuePosition > m ? i.queuePosition : m,
        ) +
        1;
    final shuffled = [...rejected]..shuffle(_random);
    final positions = {
      for (var i = 0; i < shuffled.length; i++) shuffled[i].id: startPos + i,
    };

    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (positions.containsKey(item.id))
            item.copyWith(
              status: DeckPoseStatus.pending,
              queuePosition: positions[item.id],
              lastActionAt: DateTime.now(),
            )
          else
            item,
      ],
    );
    unawaited(_persist());
    return shuffled.length;
  }

  void clearLocalLibrary() {
    // Keep Serverpod community templates available if refreshed later.
    state = const PoseDeckState(
      items: [],
      defaultOpacity: 0.50,
      showOnboarding: true,
    );
    ref.invalidate(poseTemplatesProvider);
    unawaited(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_prefsKey);
        final docs = await getApplicationDocumentsDirectory();
        await Directory('${docs.path}/library').delete(recursive: true);
      } catch (_) {
        // Best-effort cleanup for this test build.
      }
    }());
  }

  void _transition(
    String id,
    DeckPoseStatus nextStatus, {
    String? toastMessage,
    bool undoable = false,
  }) {
    DeckPoseItem? previous;
    final updated = [
      for (final item in state.items)
        if (item.id == id)
          () {
            previous = item;
            return item.copyWith(
              status: nextStatus,
              lastActionAt: DateTime.now(),
            );
          }()
        else
          item,
    ];
    if (previous == null) return;

    state = state.copyWith(
      items: updated,
      undo: (undoable && toastMessage != null)
          ? UndoSnapshot(message: toastMessage, previousItem: previous!)
          : null,
      clearUndo: !undoable,
    );
    unawaited(_persist());
  }

  List<DeckPoseItem> _itemsFromTemplates(List<PoseTemplate> templates) {
    return [
      for (var i = 0; i < templates.length; i++)
        DeckPoseItem(
          id: 'tpl_${templates[i].id ?? templates[i].imageUrl.hashCode}',
          source: DeckPoseSource.community,
          status: DeckPoseStatus.pending,
          importedAt: templates[i].createdAt,
          lastActionAt: templates[i].createdAt,
          queuePosition: i,
          aspectRatio: 0.80,
          templateId: templates[i].id,
          imageUrl: templates[i].imageUrl,
          anglesJson: templates[i].anglesJson,
          category: templates[i].category,
          sourceType: 'community',
        ),
    ];
  }
}
