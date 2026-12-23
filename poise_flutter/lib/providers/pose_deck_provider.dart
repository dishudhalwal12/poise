import 'dart:math';

import 'package:flutter/foundation.dart';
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

    return PoseDeckState(
      items: seededItems,
      defaultOpacity: 0.50,
      showOnboarding: true,
    );
  }

  void dismissOnboarding() {
    state = state.copyWith(showOnboarding: false);
  }

  void setDefaultOpacity(double value) {
    state = state.copyWith(defaultOpacity: value.clamp(0.05, 0.95));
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
        ),
      );
    }

    if (added.isNotEmpty) {
      state = state.copyWith(items: [...state.items, ...added]);
    }
  }

  int addLocalImages(
    List<
      ({Uint8List bytes, String? path, double aspectRatio, String? anglesJson})
    >
    picks,
  ) {
    if (picks.isEmpty) return 0;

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
          localBytes: pick.bytes,
          localFilePath: pick.path,
          anglesJson: pick.anglesJson,
          category: 'Local',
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
    return newItems.length;
  }

  void updateExtractedAngles(String id, String anglesJson) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == id) item.copyWith(anglesJson: anglesJson) else item,
      ],
    );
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
  }

  void dismissToast() {
    state = state.copyWith(clearUndo: true);
  }

  int newShuffledPass() {
    final eligible = state.items
        .where(
          (i) =>
              i.status == DeckPoseStatus.recreated ||
              i.status == DeckPoseStatus.recreateSelected ||
              i.status == DeckPoseStatus.wishlisted,
        )
        .toList();
    if (eligible.isEmpty) return 0;

    eligible.shuffle(_random);
    final newPositions = <String, int>{
      for (var i = 0; i < eligible.length; i++) eligible[i].id: i,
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
        ),
    ];
  }
}
