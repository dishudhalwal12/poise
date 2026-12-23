// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/poise_theme.dart';
import '../../core/utils/board_sync_service.dart';
import '../../providers/board_sync_provider.dart';
import '../../core/utils/pose_ml_service.dart';
import '../../providers/client_provider.dart';
import '../../providers/pose_deck_provider.dart';
import '../../screens/sign_in_screen.dart';
import '../../widgets/deck_pose_image.dart';

/// Faithfully ported Settings screen from the teammate's repo, adapted for
/// Poise's in-app ML Pose Matcher & Serverpod 4 account controls.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _confirmClear = false;

  Future<void> _openSignIn() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PoiseColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.of(sheetContext).size.height * 0.72,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: SignInScreen(
            child: Builder(
              builder: (ctx) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();
                });
                return const Center(
                  child: CircularProgressIndicator(color: PoiseColors.purpleHi),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deck = ref.watch(poseDeckProvider);
    final isSignedIn = ref.watch(isAuthenticatedProvider);
    final opacityPct = (deck.defaultOpacity * 100).round();

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Row(
              children: [
                const SizedBox(width: 40),
                const Expanded(
                  child: Column(
                    children: [
                      Text(
                        'Settings',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Poise · ML Pose Matcher',
                        style: TextStyle(
                          fontSize: 12,
                          color: PoiseColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PoiseCircleButton(
                  size: 40,
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh status',
                  onPressed: () => setState(() {}),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _MicroHeading('Overlay & matcher defaults'),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'ML Kit pose engine',
                        style: TextStyle(color: PoiseColors.inkBody),
                      ),
                      _StatusChip(
                        label: PoseMlService.isSupported
                            ? 'On-device ready'
                            : 'Web preview',
                        color: PoseMlService.isSupported
                            ? const Color(0xFF7EE787)
                            : PoiseColors.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Default opacity',
                        style: TextStyle(color: PoiseColors.inkBody),
                      ),
                      _StatusChip(
                        label: '$opacityPct%',
                        color: PoiseColors.inkBody,
                      ),
                    ],
                  ),
                  Slider(
                    value: deck.defaultOpacity,
                    min: 0.05,
                    max: 0.95,
                    onChanged: (v) => ref
                        .read(poseDeckProvider.notifier)
                        .setDefaultOpacity(v),
                  ),
                  const Text(
                    'Applied automatically when opening the in-app Live Pose Matcher Camera.',
                    style: TextStyle(
                      fontSize: 13,
                      color: PoiseColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const _MicroHeading('Account'),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Serverpod Cloud auth',
                        style: TextStyle(color: PoiseColors.inkBody),
                      ),
                      _StatusChip(
                        label: isSignedIn ? 'Signed in' : 'Guest',
                        color: isSignedIn
                            ? const Color(0xFF7EE787)
                            : PoiseColors.inkSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () async {
                      if (isSignedIn) {
                        await ref
                            .read(isAuthenticatedProvider.notifier)
                            .signOut();
                      } else {
                        await _openSignIn();
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: PoiseColors.surfaceElevated,
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: PoiseColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: Text(isSignedIn ? 'Sign out' : 'Sign in'),
                  ),
                  const SizedBox(height: 24),
                  const _MicroHeading('Storage'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(
                        label: '${deck.items.length} total',
                        color: PoiseColors.inkBody,
                      ),
                      _StatusChip(
                        label: '${deck.pending.length} pending',
                        color: PoiseColors.inkBody,
                      ),
                      _StatusChip(
                        label: '${deck.wishlisted.length} wishlisted',
                        color: PoiseColors.inkBody,
                      ),
                      _StatusChip(
                        label: '${deck.rejected.length} rejected',
                        color: PoiseColors.inkBody,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      OutlinedButton(
                        onPressed: deck.rejected.isEmpty
                            ? null
                            : () {
                                final count = ref
                                    .read(poseDeckProvider.notifier)
                                    .restoreRejected();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Restored $count rejected pose${count == 1 ? '' : 's'} to the feed',
                                    ),
                                  ),
                                );
                              },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: PoiseColors.surfaceElevated,
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: PoiseColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Text(
                          'Restore rejected (${deck.rejected.length})',
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          if (!_confirmClear) {
                            setState(() => _confirmClear = true);
                            return;
                          }
                          ref
                              .read(poseDeckProvider.notifier)
                              .clearLocalLibrary();
                          setState(() => _confirmClear = false);
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: PoiseColors.surfaceElevated,
                          foregroundColor: PoiseColors.error,
                          side: const BorderSide(color: PoiseColors.border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Text(
                          _confirmClear
                              ? 'Tap again to confirm clear'
                              : 'Clear local library',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const _MicroHeading('Pinned boards'),
                  const SizedBox(height: 10),
                  Builder(
                    builder: (context) {
                      final boardsState = ref.watch(boardSyncProvider);
                      if (boardsState.boards.isEmpty) {
                        return const Text(
                          'No Pinterest boards linked yet. Add one from Import.',
                          style: TextStyle(color: PoiseColors.inkSecondary),
                        );
                      }
                      final lastSynced = boardsState.boards
                          .map((b) => b.lastSyncedAt)
                          .whereType<DateTime>()
                          .fold<DateTime?>(
                            null,
                            (latest, d) =>
                                latest == null || d.isAfter(latest) ? d : latest,
                          );
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _StatusChip(
                                label:
                                    '${boardsState.boards.length} board${boardsState.boards.length == 1 ? '' : 's'} · last synced ${relativeTimeLabel(lastSynced)}',
                                color: PoiseColors.inkBody,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton(
                            onPressed: boardsState.isSyncing
                                ? null
                                : () async {
                                    final outcomes = await ref
                                        .read(boardSyncProvider.notifier)
                                        .syncAll(force: true);
                                    if (!context.mounted) return;
                                    final added = outcomes.fold<int>(
                                      0,
                                      (sum, o) => sum + o.newCount,
                                    );
                                    final firstError = outcomes
                                        .where((o) => o.isError)
                                        .firstOrNull;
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
                                  },
                            style: OutlinedButton.styleFrom(
                              backgroundColor: PoiseColors.surfaceElevated,
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: PoiseColors.border),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: const Text('Sync now'),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const _MicroHeading('About'),
                  const SizedBox(height: 10),
                  const Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _StatusChip(
                        label: 'Poise 1.0 · Serverpod 4',
                        color: PoiseColors.inkBody,
                      ),
                      _StatusChip(
                        label: 'ML Kit Pose 1.0.3',
                        color: Color(0xFF7EE787),
                      ),
                      _StatusChip(
                        label: 'Tilt Leveler ±3°',
                        color: PoiseColors.inkBody,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MicroHeading extends StatelessWidget {
  const _MicroHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.54,
        color: PoiseColors.inkSecondary,
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: PoiseColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PoiseColors.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
