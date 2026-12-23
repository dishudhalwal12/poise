import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/board_sync_service.dart';
import '../core/utils/pose_ml_service.dart';
import 'pose_deck_provider.dart';

/// A Pinterest board linked by the user for live sync.
class LinkedBoard {
  const LinkedBoard({
    required this.id,
    required this.canonicalUrl,
    required this.rssUrl,
    required this.displayName,
    this.lastSyncedAt,
    this.lastStatus = 'never',
    this.lastError,
    this.pinCount = 0,
    this.etag,
    this.lastModified,
  });

  final String id;
  final String canonicalUrl;
  final String rssUrl;
  final String displayName;
  final DateTime? lastSyncedAt;
  final String lastStatus;
  final String? lastError;
  final int pinCount;

  /// HTTP validators from the last 200 response, when Pinterest sends
  /// them. Sent back as If-None-Match / If-Modified-Since next sync.
  final String? etag;
  final String? lastModified;

  LinkedBoard copyWith({
    String? displayName,
    DateTime? lastSyncedAt,
    String? lastStatus,
    String? lastError,
    bool clearError = false,
    int? pinCount,
    String? etag,
    String? lastModified,
  }) {
    return LinkedBoard(
      id: id,
      canonicalUrl: canonicalUrl,
      rssUrl: rssUrl,
      displayName: displayName ?? this.displayName,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      lastStatus: lastStatus ?? this.lastStatus,
      lastError: clearError ? null : (lastError ?? this.lastError),
      pinCount: pinCount ?? this.pinCount,
      etag: etag ?? this.etag,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'canonicalUrl': canonicalUrl,
    'rssUrl': rssUrl,
    'displayName': displayName,
    'lastSyncedAt': lastSyncedAt?.toIso8601String(),
    'lastStatus': lastStatus,
    'lastError': lastError,
    'pinCount': pinCount,
    'etag': etag,
    'lastModified': lastModified,
  };

  factory LinkedBoard.fromJson(Map<String, dynamic> json) {
    return LinkedBoard(
      id: json['id'] as String? ?? '',
      canonicalUrl: json['canonicalUrl'] as String? ?? '',
      rssUrl: json['rssUrl'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      lastSyncedAt: json['lastSyncedAt'] is String
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
      lastStatus: json['lastStatus'] as String? ?? 'never',
      lastError: json['lastError'] as String?,
      pinCount: (json['pinCount'] as num?)?.toInt() ?? 0,
      etag: json['etag'] as String?,
      lastModified: json['lastModified'] as String?,
    );
  }
}

class BoardSyncState {
  const BoardSyncState({this.boards = const [], this.syncingBoardId});

  final List<LinkedBoard> boards;
  final String? syncingBoardId;

  bool get hasBoards => boards.isNotEmpty;
  bool get isSyncing => syncingBoardId != null;

  BoardSyncState copyWith({
    List<LinkedBoard>? boards,
    String? syncingBoardId,
    bool clearSyncing = false,
  }) {
    return BoardSyncState(
      boards: boards ?? this.boards,
      syncingBoardId: clearSyncing
          ? null
          : (syncingBoardId ?? this.syncingBoardId),
    );
  }
}

class SyncOutcome {
  const SyncOutcome({
    required this.boardId,
    required this.newCount,
    required this.fetchedCount,
    this.errorMessage,
    this.skipped = false,
    this.notModified = false,
  });

  final String boardId;
  final int newCount;
  final int fetchedCount;
  final String? errorMessage;

  /// True when no request was made (45s cooldown or a sync already
  /// in flight for this board).
  final bool skipped;

  /// True when Pinterest answered 304 to our conditional request.
  final bool notModified;

  bool get isError => errorMessage != null;
}

final boardSyncProvider =
    NotifierProvider<BoardSyncNotifier, BoardSyncState>(
      BoardSyncNotifier.new,
    );

/// Owns linked Pinterest boards and the sync cadence helpers.
///
/// Cadence (event-driven only — Pinterest is never timer-polled):
/// - instant sync on link / manual "Sync now" (force)
/// - silent sync when the swipe deck empties (shell listener, force=false)
/// - resume check only when the last sync is over 5 minutes old
/// Every sync honours a 45s per-board cooldown and a single in-flight
/// lock unless forced. Failures are single-attempt and surfaced via
/// the board's lastError/outcome; the next user-triggered sync retries.
class BoardSyncNotifier extends Notifier<BoardSyncState> {
  static const _prefsKey = 'poise_boards_v1';
  final BoardSyncService _service = const BoardSyncService();

  @override
  BoardSyncState build() {
    unawaited(_loadPersisted());
    return const BoardSyncState();
  }

  Future<void> _loadPersisted() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawBoards = (decoded['boards'] as List?) ?? const [];
      final boards = [
        for (final entry in rawBoards)
          if (entry is Map<String, dynamic>) LinkedBoard.fromJson(entry),
      ];
      state = BoardSyncState(boards: boards);
    } catch (_) {
      // Keep the empty in-memory state.
    }
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode({
          'boards': state.boards.map((b) => b.toJson()).toList(),
        }),
      );
    } catch (_) {
      // Best-effort for this build.
    }
  }

  void _replaceBoard(LinkedBoard updated) {
    state = state.copyWith(
      boards: [
        for (final b in state.boards) b.id == updated.id ? updated : b,
      ],
    );
    unawaited(_persist());
  }

  /// Links (or re-syncs) a board from a user-pasted URL. Regional
  /// domains and `pin.it` short links are normalized/resolved here.
  /// Throws [BoardSyncException] only for unresolvable input; fetch
  /// failures are recorded on the board and returned in the outcome.
  Future<SyncOutcome> linkBoard(String rawUrl) async {
    final refBoard = await _service.resolveBoardRef(rawUrl);
    var board = state.boards
        .where((b) => b.id == refBoard.id)
        .firstOrNull;
    if (board == null) {
      board = LinkedBoard(
        id: refBoard.id,
        canonicalUrl: refBoard.canonicalUrl,
        rssUrl: refBoard.rssUrl,
        displayName: refBoard.displayName,
      );
      state = state.copyWith(boards: [...state.boards, board]);
      await _persist();
    }
    return syncBoard(board.id, force: true);
  }

  void unlinkBoard(String boardId) {
    // Deck items from this board stay exactly as they are: wishlisted
    // and recreated poses are never touched by unlinking.
    state = state.copyWith(
      boards: [for (final b in state.boards) if (b.id != boardId) b],
    );
    unawaited(_persist());
  }

  /// Single-attempt sync. Automatic retries were removed on purpose:
  /// Pinterest must never be hammered by a clock. The next manual or
  /// event-driven trigger is the retry, and the 45s cooldown below
  /// (plus conditional requests) keeps request volume minimal.
  Future<SyncOutcome> syncBoard(String boardId, {bool force = false}) async {
    final board = state.boards.where((b) => b.id == boardId).firstOrNull;
    if (board == null) {
      return SyncOutcome(
        boardId: boardId,
        newCount: 0,
        fetchedCount: 0,
        errorMessage: 'Board is no longer linked.',
      );
    }
    // In-flight lock: one board sync at a time, no duplicate fetches.
    if (state.syncingBoardId != null) {
      return SyncOutcome(
        boardId: boardId,
        newCount: 0,
        fetchedCount: board.pinCount,
        skipped: true,
      );
    }
    // 45s per-board cooldown for automatic triggers (empty deck,
    // resume). Manual Sync now / fresh links pass force: true.
    if (!force &&
        board.lastSyncedAt != null &&
        DateTime.now().difference(board.lastSyncedAt!) <
            const Duration(seconds: 45)) {
      return SyncOutcome(
        boardId: boardId,
        newCount: 0,
        fetchedCount: board.pinCount,
        skipped: true,
      );
    }
    state = state.copyWith(syncingBoardId: boardId);
    try {
      final refBoard = BoardRef(
        username: board.id.split('/').first,
        boardSlug: board.id.split('/').skip(1).join('/'),
        canonicalUrl: board.canonicalUrl,
        rssUrl: board.rssUrl,
      );
      final fetched = await _service.fetchBoard(
        refBoard,
        etag: board.etag,
        lastModified: board.lastModified,
      );
      if (fetched.notModified) {
        _replaceBoard(
          board.copyWith(
            lastSyncedAt: DateTime.now(),
            lastStatus: 'ok',
            clearError: true,
            etag: fetched.etag ?? board.etag,
            lastModified: fetched.lastModified ?? board.lastModified,
          ),
        );
        return SyncOutcome(
          boardId: board.id,
          newCount: 0,
          fetchedCount: board.pinCount,
          notModified: true,
        );
      }
      final displayName = fetched.title.isNotEmpty
          ? fetched.title
          : board.displayName;

      final deckNotifier = ref.read(poseDeckProvider.notifier);
      final existingPinIds = <String>{
        for (final item in ref.read(poseDeckProvider).items)
          if (item.sourceType == 'pinterest' && item.sourceId != null)
            item.sourceId!,
      };
      final freshPins = [
        for (final pin in fetched.pins)
          if (!existingPinIds.contains(pin.pinId)) pin,
      ];

      final docs = await getApplicationDocumentsDirectory();
      final libDir = Directory('${docs.path}/library');
      await libDir.create(recursive: true);

      final now = DateTime.now();
      final newItems = <DeckPoseItem>[];
      // Download in small batches so a big board does not flood the radio.
      for (var start = 0; start < freshPins.length; start += 4) {
        final batch = freshPins.skip(start).take(4);
        final downloaded = await Future.wait(
          batch.map((pin) async {
            final dest = '${libDir.path}/pin_${pin.pinId}.jpg';
            final ok = await _service.downloadFirstOk([
              upgradePinImageUrl(pin.imageUrl),
              pin.imageUrl,
            ], dest);
            return ok ? (pin, dest) : null;
          }),
        );
        for (final entry in downloaded.whereType<(BoardPin, String)>()) {
          final (pin, dest) = entry;
          // Angle extraction is best-effort: a pin with no detectable
          // person still joins the deck with null angles.
          String? anglesJson;
          try {
            anglesJson = await PoseMlService.extractAnglesOrNullFromFile(dest);
          } catch (_) {
            anglesJson = null;
          }
          var aspect = 0.80;
          try {
            final bytes = await File(dest).readAsBytes();
            final codec = await ui.instantiateImageCodec(bytes);
            final frame = await codec.getNextFrame();
            if (frame.image.height > 0) {
              aspect = frame.image.width / frame.image.height;
            }
            frame.image.dispose();
            codec.dispose();
          } catch (_) {
            // Keep the fallback aspect.
          }
          newItems.add(
            DeckPoseItem(
              id: 'pin_${pin.pinId}',
              source: DeckPoseSource.local,
              status: DeckPoseStatus.pending,
              importedAt: now,
              lastActionAt: now,
              queuePosition: 0,
              aspectRatio: aspect,
              localFilePath: dest,
              anglesJson: anglesJson,
              category: displayName,
              sourceType: 'pinterest',
              sourceId: pin.pinId,
              boardId: board.id,
            ),
          );
        }
      }

      final inserted = newItems.isNotEmpty
          ? deckNotifier.insertPinterestPins(newItems)
          : 0;

      _replaceBoard(
        board.copyWith(
          displayName: displayName,
          lastSyncedAt: DateTime.now(),
          lastStatus: 'ok',
          clearError: true,
          pinCount: fetched.pins.length,
          etag: fetched.etag ?? board.etag,
          lastModified: fetched.lastModified ?? board.lastModified,
        ),
      );
      return SyncOutcome(
        boardId: board.id,
        newCount: inserted,
        fetchedCount: fetched.pins.length,
      );
    } on BoardSyncException catch (e) {
      _replaceBoard(
        board.copyWith(lastStatus: 'error', lastError: e.message),
      );
      return SyncOutcome(
        boardId: board.id,
        newCount: 0,
        fetchedCount: 0,
        errorMessage: e.message,
      );
    } catch (e) {
      _replaceBoard(
        board.copyWith(lastStatus: 'error', lastError: e.toString()),
      );
      return SyncOutcome(
        boardId: board.id,
        newCount: 0,
        fetchedCount: 0,
        errorMessage: e.toString(),
      );
    } finally {
      state = state.copyWith(clearSyncing: true);
    }
  }

  /// Syncs every linked board sequentially. Errors are recorded per
  /// board; one failing board does not stop the others.
  Future<List<SyncOutcome>> syncAll({bool force = false}) async {
    final outcomes = <SyncOutcome>[];
    for (final board in [...state.boards]) {
      outcomes.add(await syncBoard(board.id, force: force));
    }
    return outcomes;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
