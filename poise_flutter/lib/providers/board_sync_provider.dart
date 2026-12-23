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
  });

  final String id;
  final String canonicalUrl;
  final String rssUrl;
  final String displayName;
  final DateTime? lastSyncedAt;
  final String lastStatus;
  final String? lastError;
  final int pinCount;

  LinkedBoard copyWith({
    String? displayName,
    DateTime? lastSyncedAt,
    String? lastStatus,
    String? lastError,
    bool clearError = false,
    int? pinCount,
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
  });

  final String boardId;
  final int newCount;
  final int fetchedCount;
  final String? errorMessage;

  bool get isError => errorMessage != null;
}

final boardSyncProvider =
    NotifierProvider<BoardSyncNotifier, BoardSyncState>(
      BoardSyncNotifier.new,
    );

/// Owns linked Pinterest boards and the sync cadence helpers.
///
/// Cadence (driven from the shell lifecycle):
/// - instant sync on link / manual "Sync now"
/// - auto-sync on app resume, throttled to once per 15s by the shell
/// - foreground poll every 60s while boards are linked (shell-owned timer)
/// - retryable failures (429/5xx/timeout) back off 2s → 4s → 8s here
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
    return syncBoard(board.id);
  }

  void unlinkBoard(String boardId) {
    // Deck items from this board stay exactly as they are: wishlisted
    // and recreated poses are never touched by unlinking.
    state = state.copyWith(
      boards: [for (final b in state.boards) if (b.id != boardId) b],
    );
    unawaited(_persist());
  }

  Future<BoardFetchResult> _fetchWithRetry(BoardRef refBoard) async {
    const delays = [Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8)];
    BoardSyncException? last;
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        return await _service.fetchBoard(refBoard);
      } on BoardSyncException catch (e) {
        last = e;
        if (!e.retryable || attempt == delays.length) rethrow;
        await Future<void>.delayed(delays[attempt]);
      }
    }
    throw last!;
  }

  Future<SyncOutcome> syncBoard(String boardId) async {
    final board = state.boards.where((b) => b.id == boardId).firstOrNull;
    if (board == null) {
      return SyncOutcome(
        boardId: boardId,
        newCount: 0,
        fetchedCount: 0,
        errorMessage: 'Board is no longer linked.',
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
      final fetched = await _fetchWithRetry(refBoard);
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
  Future<List<SyncOutcome>> syncAll() async {
    final outcomes = <SyncOutcome>[];
    for (final board in [...state.boards]) {
      outcomes.add(await syncBoard(board.id));
    }
    return outcomes;
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
