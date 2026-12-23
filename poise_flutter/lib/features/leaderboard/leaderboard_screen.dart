// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poise_client/poise_client.dart';

import '../../core/theme/poise_theme.dart';
import '../../providers/leaderboard_provider.dart';

/// Feature 4: Live Community Gallery & Leaderboard sorted by Top Match Score
/// or Most Recent.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sortBy = ref.watch(leaderboardSortProvider);
    final matchesAsync = ref.watch(leaderboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: PoiseColors.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Leaderboard',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                fontSize: 22,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () => ref.read(leaderboardProvider.notifier).refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Row(
              children: [
                _SortChip(
                  label: 'Top Scores',
                  icon: Icons.emoji_events_outlined,
                  selected: sortBy == 'top',
                  onTap: () =>
                      ref.read(leaderboardSortProvider.notifier).setSort('top'),
                ),
                const SizedBox(width: 10),
                _SortChip(
                  label: 'Recent',
                  icon: Icons.schedule_rounded,
                  selected: sortBy == 'recent',
                  onTap: () => ref
                      .read(leaderboardSortProvider.notifier)
                      .setSort('recent'),
                ),
              ],
            ),
          ),
          Expanded(
            child: matchesAsync.when(
              loading: () => const Center(
                child: CircularProgressIndicator(color: PoiseColors.accent),
              ),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.wifi_off_rounded,
                        size: 42,
                        color: PoiseColors.error,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Could not load leaderboard',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$error',
                        textAlign: TextAlign.center,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PoiseColors.inkSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: () =>
                            ref.read(leaderboardProvider.notifier).refresh(),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try Again'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (matches) {
                if (matches.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.leaderboard_outlined,
                            size: 46,
                            color: PoiseColors.inkMuted,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No published matches yet',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Capture a pose in the Library camera and tap "Publish to Leaderboard" to claim #1.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: PoiseColors.inkSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: PoiseColors.accent,
                  onRefresh: () =>
                      ref.read(leaderboardProvider.notifier).refresh(),
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                    itemCount: matches.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final match = matches[index];
                      return _LeaderboardCard(
                        rank: index + 1,
                        showRank: sortBy == 'top',
                        match: match,
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            color: selected ? PoiseColors.accent : PoiseColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? PoiseColors.accent : PoiseColors.border,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? PoiseColors.accentInk
                    : PoiseColors.inkSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? PoiseColors.accentInk
                      : PoiseColors.inkPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeaderboardCard extends StatelessWidget {
  const _LeaderboardCard({
    required this.rank,
    required this.showRank,
    required this.match,
  });

  final int rank;
  final bool showRank;
  final PoseMatch match;

  Color _rankColor() {
    return switch (rank) {
      1 => const Color(0xFFFFD54F),
      2 => const Color(0xFFE0E0E0),
      3 => const Color(0xFFD7A86E),
      _ => PoiseColors.inkMuted,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scoreColor = match.matchScore >= 85
        ? PoiseColors.success
        : PoiseColors.accent;

    return Container(
      decoration: BoxDecoration(
        color: PoiseColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: showRank && rank == 1
              ? _rankColor().withValues(alpha: 0.55)
              : PoiseColors.border,
        ),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (showRank) ...[
            SizedBox(
              width: 34,
              child: Text(
                '#$rank',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _rankColor(),
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 68,
              height: 86,
              child: Image.network(
                match.resultImageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: PoiseColors.surfaceElevated,
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.broken_image_outlined,
                    color: PoiseColors.inkMuted,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  match.userName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (match.wasLevel)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PoiseColors.success.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'LEVEL',
                          style: TextStyle(
                            color: PoiseColors.success,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    if (match.isReelSequence)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: PoiseColors.warning.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'REEL',
                          style: TextStyle(
                            color: PoiseColors.warning,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  _relativeTime(match.createdAt),
                  style: const TextStyle(
                    color: PoiseColors.inkMuted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${match.matchScore.round()}%',
                style: TextStyle(
                  color: scoreColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  letterSpacing: -0.5,
                ),
              ),
              const Text(
                'MATCH',
                style: TextStyle(
                  color: PoiseColors.inkMuted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().toUtc().difference(dt.toUtc());
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
