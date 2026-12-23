// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/constants/pose_constants.dart';
import '../core/theme/poise_theme.dart';

/// Displays the live joint-angle match score, 3-frame lock dots, and animated
/// green checkmark once matched >= 85% for 3 consecutive frames.
class MatchScoreBadge extends StatelessWidget {
  const MatchScoreBadge({
    super.key,
    required this.scorePercent,
    required this.consecutiveFrames,
    required this.isLocked,
    this.hint,
  });

  final double scorePercent;
  final int consecutiveFrames;
  final bool isLocked;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final color = isLocked
        ? PoiseColors.success
        : scorePercent >= 70
        ? PoiseColors.accent
        : PoiseColors.inkPrimary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isLocked
            ? PoiseColors.success.withValues(alpha: 0.22)
            : Colors.black.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isLocked ? PoiseColors.success : color.withValues(alpha: 0.35),
          width: isLocked ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: isLocked
                    ? const Icon(
                        Icons.check_circle_rounded,
                        key: ValueKey('locked'),
                        color: PoiseColors.success,
                        size: 24,
                      )
                    : Icon(
                        Icons.accessibility_new_rounded,
                        key: const ValueKey('tracking'),
                        color: color,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 8),
              Text(
                '${scorePercent.round()}%',
                style: TextStyle(
                  color: color,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(width: 10),
              // 3-frame lock indicator dots.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  PoseConstants.requiredConsecutiveFrames,
                  (i) {
                    final filled = i < consecutiveFrames;
                    return Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: filled ? PoiseColors.success : Colors.white24,
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          if (hint != null && !isLocked) ...[
            const SizedBox(height: 3),
            Text(
              hint!,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ] else if (isLocked) ...[
            const SizedBox(height: 2),
            const Text(
              'POSE LOCKED — TAP SHUTTER',
              style: TextStyle(
                color: PoiseColors.success,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.9,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
