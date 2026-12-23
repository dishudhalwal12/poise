// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/poise_theme.dart';
import '../../providers/pose_deck_provider.dart';
import '../../widgets/deck_pose_image.dart';

/// Faithfully ported Pose Detail screen from the teammate's repo.
///
/// Both the top-right camera button and the purple `Recreate` pill launch the
/// in-app Live Pose Matcher Camera (ML Kit + Tilt Leveler + green tick).
class PoseDetailScreen extends ConsumerWidget {
  const PoseDetailScreen({
    super.key,
    required this.itemId,
    required this.onBack,
    required this.onRecreate,
    required this.onBackToFeed,
  });

  final String itemId;
  final VoidCallback onBack;
  final ValueChanged<DeckPoseItem> onRecreate;
  final VoidCallback onBackToFeed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deck = ref.watch(poseDeckProvider);
    final item = deck.items.where((i) => i.id == itemId).firstOrNull;
    if (item == null) {
      return Center(
        child: TextButton(onPressed: onBack, child: const Text('Back')),
      );
    }

    final poseNum = deck.poseNumberFor(item);
    final dateLabel =
        '${_monthName(item.importedAt.month)} ${item.importedAt.day}, ${item.importedAt.year}';

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                PoiseCircleButton(
                  size: 40,
                  icon: Icons.chevron_left_rounded,
                  tooltip: 'Back',
                  onPressed: onBack,
                ),
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Pose #$poseNum',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            width: 16,
                            height: 16,
                            decoration: const BoxDecoration(
                              color: PoiseColors.badgeBlue,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.check_rounded,
                              size: 11,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${item.status == DeckPoseStatus.wishlisted ? 'Saved to Wishlist' : 'Status · ${item.statusLabel}'} · ${item.sourceLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: PoiseColors.inkSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                PoiseCircleButton(
                  size: 40,
                  icon: Icons.camera_alt_outlined,
                  tooltip: 'Recreate with live ML matcher',
                  onPressed: () => onRecreate(item),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 330,
                    width: double.infinity,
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
                    child: PoseFullImage(item: item),
                  ),
                  const SizedBox(height: 24),
                  const _MicroHeading('About this pose'),
                  const SizedBox(height: 10),
                  const Text(
                    'Open this reference in Poise\'s in-app Live Pose Matcher Camera. ML Kit tracks 8 joint angles in real time with a live horizon tilt-leveler, then flashes a green tick and haptic pulse when your shot locks at 85%+.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: PoiseColors.inkBody,
                    ),
                  ),
                  const SizedBox(height: 22),
                  const _MicroHeading('Sources & details'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _DetailChip(
                        icon: Icons.add_photo_alternate_outlined,
                        label: item.sourceLabel,
                      ),
                      _DetailChip(
                        icon: Icons.crop_rounded,
                        label:
                            'Aspect ${item.aspectRatio.toStringAsFixed(2)} : 1',
                      ),
                      _DetailChip(
                        icon: Icons.calendar_today_outlined,
                        label: 'Imported $dateLabel',
                      ),
                      _DetailChip(
                        icon: Icons.favorite_rounded,
                        label: item.statusLabel,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: () => onRecreate(item),
                        style: FilledButton.styleFrom(
                          backgroundColor: PoiseColors.purpleHi,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: const Icon(Icons.camera_alt_outlined, size: 18),
                        label: const Text(
                          'Recreate',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          ref
                              .read(poseDeckProvider.notifier)
                              .markRecreated(item.id);
                          onBack();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: PoiseColors.surfaceElevated,
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: PoiseColors.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('Mark recreated'),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          ref
                              .read(poseDeckProvider.notifier)
                              .moveBackToFeed(item.id);
                          onBackToFeed();
                        },
                        style: OutlinedButton.styleFrom(
                          backgroundColor: PoiseColors.surfaceElevated,
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: PoiseColors.border),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: const Text('Back to feed'),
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

  String _monthName(int month) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[(month - 1).clamp(0, 11)];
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

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: PoiseColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: PoiseColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: PoiseColors.inkBody),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PoiseColors.inkBody,
            ),
          ),
        ],
      ),
    );
  }
}
