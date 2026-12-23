import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/poise_theme.dart';
import '../../providers/board_sync_provider.dart';
import '../../providers/pose_deck_provider.dart';
import '../../widgets/deck_pose_image.dart';

/// Faithfully ported Tinder-style active pose deck from the teammate's repo.
///
/// - Swipe LEFT or tap red-orange `×` → Reject (undoable)
/// - Swipe RIGHT or tap green `♥` → Save to Wishlist (undoable)
/// - Swipe UP or tap purple Camera → Launch in-app ML Pose Matcher Camera
class PoseDeckScreen extends ConsumerStatefulWidget {
  const PoseDeckScreen({
    super.key,
    required this.onRecreate,
    required this.onOpenImport,
    required this.onOpenWishlist,
    required this.onOpenSettings,
    required this.onImportNow,
    this.onCheckForNewPins,
    this.onImportFullBoard,
    this.isLoadingTemplates = false,
  });

  final ValueChanged<DeckPoseItem> onRecreate;
  final VoidCallback onOpenImport;
  final VoidCallback onOpenWishlist;
  final VoidCallback onOpenSettings;
  final VoidCallback onImportNow;

  /// Empty-deck manual Pinterest check. Null hides the button.
  final VoidCallback? onCheckForNewPins;

  /// Opens the WebView full-board importer for the first linked board.
  /// Null hides the button.
  final VoidCallback? onImportFullBoard;
  final bool isLoadingTemplates;

  @override
  ConsumerState<PoseDeckScreen> createState() => _PoseDeckScreenState();
}

class _PoseDeckScreenState extends ConsumerState<PoseDeckScreen> {
  Offset _dragOffset = Offset.zero;
  bool _isDragging = false;

  static const double _swipeThreshold = 105.0;

  void _onPanUpdate(DragUpdateDetails details) {
    setState(() {
      _isDragging = true;
      _dragOffset += details.delta;
    });
  }

  void _onPanEnd(DeckPoseItem current) {
    final dx = _dragOffset.dx;
    final dy = _dragOffset.dy;
    setState(() {
      _isDragging = false;
      _dragOffset = Offset.zero;
    });

    if (dy < -_swipeThreshold) {
      widget.onRecreate(current);
    } else if (dx < -_swipeThreshold) {
      ref.read(poseDeckProvider.notifier).reject(current.id);
    } else if (dx > _swipeThreshold) {
      ref.read(poseDeckProvider.notifier).wishlist(current.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(poseDeckProvider);
    final boardsState = ref.watch(boardSyncProvider);
    final pending = deck.pending;
    final current = pending.isNotEmpty ? pending.first : null;
    final poseNumber = current != null ? deck.poseNumberFor(current) : 0;
    final dragProgress =
        (_dragOffset.dx.abs() > _dragOffset.dy.abs()
                ? _dragOffset.dx.abs()
                : _dragOffset.dy.abs())
            .clamp(0.0, _swipeThreshold) /
        _swipeThreshold;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          // Feed Header (.feed-header)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: PoiseColors.surface,
                    border: Border.all(color: PoiseColors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: current != null
                      ? DeckPoseImage(item: current)
                      : const Icon(
                          Icons.local_fire_department_outlined,
                          color: PoiseColors.inkSecondary,
                          size: 20,
                        ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Active Deck',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: PoiseColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${pending.length} pose${pending.length == 1 ? '' : 's'} left',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                PoiseCircleButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Import more photos',
                  onPressed: widget.onOpenImport,
                ),
              ],
            ),
          ),
          if (current != null) ...[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: GestureDetector(
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: (_) => _onPanEnd(current),
                  onPanCancel: () => setState(() {
                    _isDragging = false;
                    _dragOffset = Offset.zero;
                  }),
                  child: AnimatedContainer(
                    duration: _isDragging
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    transform: Matrix4.identity()
                      ..translateByDouble(
                        _dragOffset.dx,
                        _dragOffset.dy,
                        0,
                        1,
                      )
                      ..rotateZ(_dragOffset.dx / 26 * (3.14159265 / 180) * 1.4),
                    transformAlignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: PoiseColors.surface,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x73000000),
                          blurRadius: 32,
                          offset: Offset(0, 12),
                        ),
                      ],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PoseFullImage(item: current),
                        // Bottom scrim
                        const Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          height: 220,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Color(0xB8000000),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Pose X / N blur pill
                        Positioned(
                          top: 14,
                          left: 14,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: PoiseColors.badgeBg,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0x14FFFFFF),
                                  ),
                                ),
                                child: Text(
                                  'Pose $poseNumber / ${deck.items.length}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Right-edge vertical white pill (.edge-pill)
                        Positioned(
                          right: 10,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: Container(
                              width: 4,
                              height: 48,
                              decoration: BoxDecoration(
                                color: const Color(0xD9FFFFFF),
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                        // Drag stamps
                        if (_dragOffset.dx < -24)
                          Positioned(
                            top: 18,
                            right: 18,
                            child: Opacity(
                              opacity: dragProgress,
                              child: Transform.rotate(
                                angle: 12 * 3.14159265 / 180,
                                child: Container(
                                  width: 54,
                                  height: 54,
                                  decoration: const BoxDecoration(
                                    color: PoiseColors.redOrange,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 30,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_dragOffset.dx > 24)
                          Positioned(
                            top: 18,
                            left: 18,
                            child: Opacity(
                              opacity: dragProgress,
                              child: Transform.rotate(
                                angle: -12 * 3.14159265 / 180,
                                child: Container(
                                  width: 54,
                                  height: 54,
                                  decoration: const BoxDecoration(
                                    color: PoiseColors.greenHi,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.favorite_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (_dragOffset.dy < -24)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 78,
                            child: Center(
                              child: Opacity(
                                opacity: dragProgress,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: PoiseColors.purple,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    'Swipe up · Recreate',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        // Bottom caption
                        Positioned(
                          left: 18,
                          bottom: 16,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Pose #$poseNumber',
                                    style: const TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: BoxDecoration(
                                      color: PoiseColors.success,
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: PoiseColors.success.withValues(
                                            alpha: 0.25,
                                          ),
                                          spreadRadius: 3,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                current.source == DeckPoseSource.community
                                    ? 'Swipe up to match · ${current.category ?? 'Community'}'
                                    : 'Swipe up to line up',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xB8FFFFFF),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 3 Circular Gradient Action Buttons (.action-row-circles)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _ActionCircle(
                    gradient: poiseRejectGradient,
                    glowColor: PoiseColors.rejectLo,
                    icon: Icons.close_rounded,
                    tooltip: 'Reject pose',
                    onTap: () =>
                        ref.read(poseDeckProvider.notifier).reject(current.id),
                  ),
                  const SizedBox(width: 22),
                  _ActionCircle(
                    gradient: poiseRecreateGradient,
                    glowColor: PoiseColors.purpleLo,
                    icon: Icons.camera_alt_outlined,
                    tooltip: 'Recreate with live ML matcher',
                    onTap: () => widget.onRecreate(current),
                  ),
                  const SizedBox(width: 22),
                  _ActionCircle(
                    gradient: poiseWishGradient,
                    glowColor: PoiseColors.greenLo,
                    icon: Icons.favorite_rounded,
                    tooltip: 'Save to Wishlist',
                    onTap: () => ref
                        .read(poseDeckProvider.notifier)
                        .wishlist(current.id),
                  ),
                ],
              ),
            ),
          ] else
            Expanded(
              child: widget.isLoadingTemplates && deck.items.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: PoiseColors.purpleHi,
                      ),
                    )
                  : _EmptyDeckView(
                      hasLinkedBoards: boardsState.hasBoards,
                      isCheckingPins: boardsState.isSyncing,
                      onCheckForNewPins: widget.onCheckForNewPins,
                      onImportFullBoard: widget.onImportFullBoard,
                      wishlistCount: deck.wishlisted.length,
                      rejectedCount: deck.rejected.length,
                      onOpenWishlist: widget.onOpenWishlist,
                      onImportMore: widget.onImportNow,
                      onShuffle: () {
                        final count = ref
                            .read(poseDeckProvider.notifier)
                            .newShuffledPass();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              count > 0
                                  ? 'New shuffled pass: $count pose${count == 1 ? '' : 's'}'
                                  : 'No poses to reshuffle — import more photos',
                            ),
                          ),
                        );
                      },
                      onOpenSettings: widget.onOpenSettings,
                    ),
            ),
        ],
      ),
    );
  }
}

class _ActionCircle extends StatelessWidget {
  const _ActionCircle({
    required this.gradient,
    required this.glowColor,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final Gradient gradient;
  final Color glowColor;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: gradient,
            boxShadow: [
              BoxShadow(
                color: glowColor.withValues(alpha: 0.42),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 26),
        ),
      ),
    );
  }
}

class _EmptyDeckView extends StatelessWidget {
  const _EmptyDeckView({
    required this.wishlistCount,
    required this.rejectedCount,
    required this.onOpenWishlist,
    required this.onImportMore,
    required this.onShuffle,
    required this.onOpenSettings,
    this.hasLinkedBoards = false,
    this.isCheckingPins = false,
    this.onCheckForNewPins,
    this.onImportFullBoard,
  });

  final int wishlistCount;
  final int rejectedCount;
  final VoidCallback onOpenWishlist;
  final VoidCallback onImportMore;
  final VoidCallback onShuffle;
  final VoidCallback onOpenSettings;
  final bool hasLinkedBoards;
  final bool isCheckingPins;
  final VoidCallback? onCheckForNewPins;
  final VoidCallback? onImportFullBoard;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PoiseColors.surface,
                border: Border.all(color: PoiseColors.border),
              ),
              child: const Icon(
                Icons.local_fire_department_outlined,
                color: PoiseColors.inkSecondary,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Deck cleared',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'No poses left to review.',
              style: TextStyle(color: PoiseColors.inkSecondary, fontSize: 14),
            ),
            if (hasLinkedBoards) ...[
              const SizedBox(height: 8),
              Text(
                isCheckingPins
                    ? 'Checking for new pins…'
                    : 'All caught up · no new pins yet',
                style: const TextStyle(
                  color: PoiseColors.inkSecondary,
                  fontSize: 13,
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: 260,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasLinkedBoards && onCheckForNewPins != null) ...[
                    FilledButton(
                      onPressed: isCheckingPins ? null : onCheckForNewPins,
                      style: FilledButton.styleFrom(
                        backgroundColor: PoiseColors.purpleHi,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: Text(
                        isCheckingPins ? 'Checking…' : 'Check for new pins',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (hasLinkedBoards && onImportFullBoard != null) ...[
                    OutlinedButton(
                      onPressed: onImportFullBoard,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: PoiseColors.surfaceElevated,
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: PoiseColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      child: const Text(
                        'Import All Pins (WebView)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton(
                    onPressed: onOpenWishlist,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: PoiseColors.surfaceElevated,
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: PoiseColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text('Wishlist ($wishlistCount)'),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: onImportMore,
                    style: FilledButton.styleFrom(
                      backgroundColor: PoiseColors.purpleHi,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text('Import more'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: onShuffle,
                    style: OutlinedButton.styleFrom(
                      backgroundColor: PoiseColors.surfaceElevated,
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: PoiseColors.border),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text('New shuffled pass'),
                  ),
                ],
              ),
            ),
            if (rejectedCount > 0) ...[
              const SizedBox(height: 10),
              TextButton(
                onPressed: onOpenSettings,
                child: Text(
                  'Restore rejected in Settings ($rejectedCount)',
                  style: const TextStyle(color: PoiseColors.inkSecondary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
