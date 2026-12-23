import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/theme/poise_theme.dart';
import '../../core/utils/board_sync_service.dart';
import '../../providers/board_sync_provider.dart';
import '../../providers/pose_deck_provider.dart';
import '../../providers/pose_templates_provider.dart';
import '../camera/pose_camera_screen.dart';
import '../deck/import_library_screen.dart';
import '../deck/pinterest_board_import_screen.dart';
import '../deck/pose_deck_screen.dart';
import '../deck/pose_detail_screen.dart';
import '../deck/wishlist_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../settings/settings_screen.dart';

enum _PoiseTab { feed, wishlist, importLib, settings, detail }

/// Primary application shell adopting the teammate's exact Onboarding → Swipe
/// Feed → Wishlist / Import / Detail / Settings experience while keeping the
/// live Serverpod Leaderboard and in-app ML Pose Matcher Camera seamlessly wired.
class PoiseShellScreen extends ConsumerStatefulWidget {
  const PoiseShellScreen({super.key});

  @override
  ConsumerState<PoiseShellScreen> createState() => _PoiseShellScreenState();
}

class _PoiseShellScreenState extends ConsumerState<PoiseShellScreen>
    with WidgetsBindingObserver {
  final _picker = ImagePicker();

  _PoiseTab _tab = _PoiseTab.feed;
  _PoiseTab _detailBack = _PoiseTab.wishlist;
  String? _detailItemId;
  bool _isImporting = false;
  String? _onboardNotice;
  Timer? _toastTimer;
  ProviderSubscription<PoseDeckState>? _deckSub;

  static const MethodChannel _shareChannel = MethodChannel(
    'poise/share_intent',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _shareChannel.setMethodCallHandler(_onShareMethodCall);
    // Event-driven Pinterest sync: fire once when the swipe deck
    // transitions pending -> empty. The provider's 45s cooldown and
    // in-flight lock stop any refetch loop; there is no timer poll.
    _deckSub = ref.listenManual<PoseDeckState>(poseDeckProvider, (
      prev,
      next,
    ) {
      if (prev != null && prev.pending.isNotEmpty && next.pending.isEmpty) {
        unawaited(_onDeckEmptied());
      }
    });
    unawaited(_checkPendingNativeShare());
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _deckSub?.close();
    WidgetsBinding.instance.removeObserver(this);
    _shareChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkPendingNativeShare());
      _maybeAutoSyncOnResume();
    }
    // No background work on pause: Pinterest is never timer-polled.
  }

  /// Resume/cold-start check only: sync when the most recent board
  /// sync is over 5 minutes old (or never happened). The provider's
  /// 45s per-board cooldown still applies on top of this.
  void _maybeAutoSyncOnResume() {
    final boards = ref.read(boardSyncProvider).boards;
    if (boards.isEmpty) return;
    final latest = boards
        .map((b) => b.lastSyncedAt)
        .whereType<DateTime>()
        .fold<DateTime?>(
          null,
          (latest, d) => latest == null || d.isAfter(latest) ? d : latest,
        );
    if (latest != null &&
        DateTime.now().difference(latest) < const Duration(minutes: 5)) {
      return;
    }
    unawaited(ref.read(boardSyncProvider.notifier).syncAll());
  }

  Future<void> _onDeckEmptied() async {
    if (!ref.read(boardSyncProvider).hasBoards) return;
    // One silent attempt. New pins (if any) insert straight into the
    // deck and the feed rebuilds by itself; with none new, the empty
    // state shows "All caught up" plus a manual check button.
    await ref.read(boardSyncProvider.notifier).syncAll();
  }

  Future<void> _manualCheckFromEmptyDeck() async {
    final outcomes = await ref
        .read(boardSyncProvider.notifier)
        .syncAll(force: true);
    if (!mounted) return;
    final added = outcomes.fold<int>(0, (sum, o) => sum + o.newCount);
    final firstError = outcomes.where((o) => o.isError).firstOrNull;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          firstError != null
              ? 'Sync failed: ${firstError.errorMessage}'
              : added > 0
              ? 'Synced · +$added new poses'
              : 'Board up to date',
        ),
      ),
    );
  }

  Future<void> _openFullBoardImport() async {
    final board = ref.read(boardSyncProvider).boards.firstOrNull;
    if (board == null || !mounted) return;
    final count = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(
        builder: (_) => PinterestBoardImportWebView(board: board),
      ),
    );
    if (!mounted || count == null || count == 0) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Imported $count pins')));
  }

  Future<dynamic> _onShareMethodCall(MethodCall call) async {
    if (call.method == 'sharedText') {
      final text = call.arguments as String?;
      if (text != null && text.isNotEmpty) {
        await _handleSharedText(text);
      }
    }
    return null;
  }

  Future<void> _checkPendingNativeShare() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getString('poise_pending_share_text');
      if (pending != null && pending.isNotEmpty) {
        await prefs.remove('poise_pending_share_text');
        await _handleSharedText(pending);
      }
    } catch (_) {
      // Best-effort for this test build.
    }
  }

  Future<void> _handleSharedText(String text) async {
    final lower = text.toLowerCase();
    if (!lower.contains('pinterest.') && !lower.contains('pin.it')) return;
    if (mounted) setState(() => _tab = _PoiseTab.importLib);
    await _syncBoardFromUrl(text, goToFeedOnSuccess: false);
  }

  Future<bool> _syncBoardFromUrl(
    String url, {
    required bool goToFeedOnSuccess,
  }) async {
    try {
      final outcome = await ref.read(boardSyncProvider.notifier).linkBoard(url);
      if (!mounted) return false;
      if (outcome.isError) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sync failed: ${outcome.errorMessage}')),
        );
        return false;
      }
      if (goToFeedOnSuccess) {
        ref.read(poseDeckProvider.notifier).dismissOnboarding();
        setState(() => _tab = _PoiseTab.feed);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.newCount > 0
                ? 'Synced · +${outcome.newCount} new poses'
                : 'Board up to date',
          ),
        ),
      );
      return true;
    } on BoardSyncException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Sync failed: $e')));
      }
    }
    return false;
  }

  Future<void> _importLocalPhotos() async {
    setState(() {
      _isImporting = true;
      _onboardNotice = null;
    });
    try {
      final files = await _picker.pickMultiImage(
        maxWidth: 1600,
        imageQuality: 88,
      );
      if (files.isEmpty) {
        if (!mounted) return;
        setState(() {
          _isImporting = false;
          _onboardNotice = 'Image pick cancelled';
        });
        return;
      }

      final picks =
          <({String? path, double aspectRatio, String? anglesJson})>[];

      // Copy picks into app-private storage first: picker cache paths do
      // not survive a restart, copied files do (persistence fix).
      final docs = await getApplicationDocumentsDirectory();
      final libDir = Directory('${docs.path}/library');
      await libDir.create(recursive: true);

      for (var i = 0; i < files.length; i++) {
        final file = files[i];
        final stored = File(
          '${libDir.path}/${DateTime.now().microsecondsSinceEpoch}_$i.jpg',
        );
        await File(file.path).copy(stored.path);
        final bytes = await stored.readAsBytes();

        var aspectRatio = 0.80;
        try {
          final codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          if (frame.image.height > 0) {
            aspectRatio = frame.image.width / frame.image.height;
          }
          frame.image.dispose();
          codec.dispose();
        } catch (_) {
          // Keep the 0.80 fallback aspect for undecodable images.
        }

        // No ML extraction on the import path: photos join the deck
        // immediately (anglesJson null) and extraction runs in the
        // background afterwards via scheduleAngleExtraction.
        picks.add((
          path: stored.path,
          aspectRatio: aspectRatio,
          anglesJson: null,
        ));
      }

      final deckNotifier = ref.read(poseDeckProvider.notifier);
      final addedItems = deckNotifier.addLocalImages(picks);
      final added = addedItems.length;
      if (addedItems.isNotEmpty) {
        deckNotifier.scheduleAngleExtraction(addedItems);
      }
      if (!mounted) return;
      setState(() {
        _isImporting = false;
        _tab = _PoiseTab.feed;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Imported $added photo${added == 1 ? '' : 's'}'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isImporting = false;
        _onboardNotice = 'Import failed: $e';
      });
    }
  }

  /// Replaces the teammate's external Snapchat / system camera launch with our
  /// in-app Live Pose Matcher Camera (ML Kit + Tilt Leveler + green tick).
  void _recreateInApp(DeckPoseItem item) {
    final opacity = ref.read(poseDeckProvider).defaultOpacity;
    ref.read(poseDeckProvider.notifier).markRecreateSelected(item.id);

    Navigator.of(context).push(
      MaterialPageRoute<int>(
        builder: (_) => PoseCameraScreen(
          deckItem: item,
          initialOpacity: opacity,
          onCaptured: () {
            ref.read(poseDeckProvider.notifier).markRecreated(item.id);
          },
        ),
      ),
    );
  }

  void _openDetail(DeckPoseItem item, _PoiseTab from) {
    setState(() {
      _detailItemId = item.id;
      _detailBack = from;
      _tab = _PoiseTab.detail;
    });
  }

  void _scheduleToastDismiss(UndoSnapshot? undo) {
    _toastTimer?.cancel();
    if (undo != null) {
      _toastTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) {
          ref.read(poseDeckProvider.notifier).dismissToast();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<PoseDeckState>(poseDeckProvider, (prev, next) {
      if (prev?.undo != next.undo) {
        _scheduleToastDismiss(next.undo);
      }
    });

    final deck = ref.watch(poseDeckProvider);
    final templatesAsync = ref.watch(poseTemplatesProvider);

    if (deck.showOnboarding) {
      return OnboardingScreen(
        hasItems: deck.items.isNotEmpty,
        isBusy: _isImporting,
        notice: _onboardNotice,
        onGetStarted: _importLocalPhotos,
        onSyncBoardUrl: (url) =>
            _syncBoardFromUrl(url, goToFeedOnSuccess: true),
        onExploreDeck: () {
          ref.read(poseDeckProvider.notifier).dismissOnboarding();
          setState(() => _tab = _PoiseTab.feed);
        },
      );
    }

    final activeNavTab = _tab == _PoiseTab.detail ? _detailBack : _tab;

    final Widget body = switch (_tab) {
      _PoiseTab.feed => PoseDeckScreen(
        isLoadingTemplates: templatesAsync.isLoading,
        onRecreate: _recreateInApp,
        onOpenImport: () => setState(() => _tab = _PoiseTab.importLib),
        onOpenWishlist: () => setState(() => _tab = _PoiseTab.wishlist),
        onOpenSettings: () => setState(() => _tab = _PoiseTab.settings),
        onImportNow: _importLocalPhotos,
        onCheckForNewPins: _manualCheckFromEmptyDeck,
        onImportFullBoard: _openFullBoardImport,
      ),
      _PoiseTab.wishlist => WishlistScreen(
        onOpenDetail: (item) => _openDetail(item, _PoiseTab.wishlist),
        onOpenImport: () => setState(() => _tab = _PoiseTab.importLib),
        onBrowseDeck: () => setState(() => _tab = _PoiseTab.feed),
      ),
      _PoiseTab.importLib => ImportLibraryScreen(
        isBusy: _isImporting,
        onImportLocalPhotos: _importLocalPhotos,
        onOpenDetail: (item) => _openDetail(item, _PoiseTab.importLib),
      ),
      _PoiseTab.settings => const SettingsScreen(),
      _PoiseTab.detail => PoseDetailScreen(
        itemId: _detailItemId ?? '',
        onBack: () => setState(() => _tab = _detailBack),
        onRecreate: _recreateInApp,
        onBackToFeed: () => setState(() => _tab = _PoiseTab.feed),
      ),
    };

    return Scaffold(
      backgroundColor: PoiseColors.background,
      body: Stack(
        children: [
          body,
          if (deck.undo != null)
            Positioned(
              left: 16,
              right: 16,
              // Float above the deck action buttons + bottom nav instead
              // of covering them (nav ~64dp + actions ~92dp + margin).
              bottom: 148,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C30),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: PoiseColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x59000000),
                        blurRadius: 20,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          deck.undo!.message,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      InkWell(
                        onTap: () =>
                            ref.read(poseDeckProvider.notifier).undoLast(),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: PoiseColors.purple,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.undo_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Undo',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
      // Minimal icon-only bottom nav matching teammate's reference design.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _NavIconButton(
                icon: Icons.local_fire_department_rounded,
                tooltip: 'Feed',
                active: activeNavTab == _PoiseTab.feed,
                onTap: () => setState(() => _tab = _PoiseTab.feed),
              ),
              _NavIconButton(
                icon: Icons.favorite_rounded,
                tooltip: 'Wishlist',
                active: activeNavTab == _PoiseTab.wishlist,
                onTap: () => setState(() => _tab = _PoiseTab.wishlist),
              ),
              _NavIconButton(
                icon: Icons.photo_library_rounded,
                tooltip: 'Import',
                active: activeNavTab == _PoiseTab.importLib,
                onTap: () => setState(() => _tab = _PoiseTab.importLib),
              ),
              _NavIconButton(
                icon: Icons.person_rounded,
                tooltip: 'Settings',
                active: activeNavTab == _PoiseTab.settings,
                onTap: () => setState(() => _tab = _PoiseTab.settings),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: SizedBox(
        width: 56,
        height: 40,
        child: IconButton(
          onPressed: onTap,
          icon: Icon(
            icon,
            size: 24,
            color: active ? Colors.white : PoiseColors.inkMuted,
          ),
        ),
      ),
    );
  }
}
