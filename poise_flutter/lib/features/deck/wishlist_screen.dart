import 'dart:ui';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/poise_theme.dart';
import '../../providers/pose_deck_provider.dart';
import '../../widgets/deck_pose_image.dart';

/// Faithfully ported 2-column Wishlist screen from the teammate's repo.
class WishlistScreen extends ConsumerWidget {
  const WishlistScreen({
    super.key,
    required this.onOpenDetail,
    required this.onOpenImport,
    required this.onBrowseDeck,
  });

  final ValueChanged<DeckPoseItem> onOpenDetail;
  final VoidCallback onOpenImport;
  final VoidCallback onBrowseDeck;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deck = ref.watch(poseDeckProvider);
    final wishlisted = deck.wishlisted;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Row(
              children: [
                const SizedBox(width: 40),
                Expanded(
                  child: Column(
                    children: [
                      const Text(
                        'Wishlist',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${wishlisted.length} saved pose${wishlisted.length == 1 ? '' : 's'}',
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
                  icon: Icons.add_rounded,
                  tooltip: 'Import more photos',
                  onPressed: onOpenImport,
                ),
              ],
            ),
          ),
          Expanded(
            child: wishlisted.isEmpty
                ? Center(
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
                              Icons.favorite_border_rounded,
                              color: PoiseColors.inkSecondary,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Nothing saved yet',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Swipe right or tap ♥ on a pose to save it here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: PoiseColors.inkSecondary,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: onBrowseDeck,
                            style: FilledButton.styleFrom(
                              backgroundColor: PoiseColors.purpleHi,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            child: const Text('Browse the deck'),
                          ),
                        ],
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                          childAspectRatio: 0.82,
                        ),
                    itemCount: wishlisted.length,
                    itemBuilder: (context, index) {
                      final item = wishlisted[index];
                      final poseNum = deck.poseNumberFor(item);
                      return _GridPoseCard(
                        item: item,
                        title: 'Pose #$poseNum',
                        badge: 'Wishlisted',
                        badgeColor: const Color(0xFF7EE787),
                        onTap: () => onOpenDetail(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _GridPoseCard extends StatelessWidget {
  const _GridPoseCard({
    required this.item,
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.onTap,
  });

  final DeckPoseItem item;
  final String title;
  final String badge;
  final Color badgeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(
          color: PoiseColors.surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: PoiseColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            DeckPoseImage(item: item, alignment: Alignment.topCenter),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 110,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.transparent, Color(0x90000000)],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 44,
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            Positioned(
              left: 12,
              bottom: 10,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: PoiseColors.badgeBg,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: badgeColor.withValues(alpha: 0.38),
                      ),
                    ),
                    child: Text(
                      badge,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
