import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/theme/poise_theme.dart';

/// Live horizon tilt indicator rendered over the camera preview.
///
/// Turns vivid green when the phone is level within ±3°.
class TiltLevelIndicator extends StatelessWidget {
  const TiltLevelIndicator({
    super.key,
    required this.tiltDegrees,
    this.isAvailable = true,
  });

  /// Roll angle in degrees (`0.0` = perfectly level).
  final double tiltDegrees;

  /// False on desktop/web environments without an accelerometer.
  final bool isAvailable;

  bool get isLevel => tiltDegrees.abs() <= 3.0;

  @override
  Widget build(BuildContext context) {
    if (!isAvailable) {
      return const SizedBox.shrink();
    }

    final color = isLevel ? PoiseColors.success : PoiseColors.warning;
    final clampedAngle = (tiltDegrees.clamp(-25.0, 25.0)) * (math.pi / 180.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 148,
          height: 30,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: color.withValues(alpha: 0.6), width: 1.1),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Fixed center crosshair ticks.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 10),
                    child: Container(
                      width: 10,
                      height: 1.5,
                      color: Colors.white38,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Container(
                      width: 10,
                      height: 1.5,
                      color: Colors.white38,
                    ),
                  ),
                ],
              ),
              // Rotating horizon bar.
              Transform.rotate(
                angle: -clampedAngle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 90),
                  width: 68,
                  height: isLevel ? 3.0 : 2.0,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: isLevel
                        ? [
                            BoxShadow(
                              color: PoiseColors.success.withValues(alpha: 0.7),
                              blurRadius: 8,
                            ),
                          ]
                        : null,
                  ),
                ),
              ),
              // Center dot.
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isLevel
              ? 'LEVEL'
              : '${tiltDegrees > 0 ? '+' : ''}${tiltDegrees.toStringAsFixed(1)}°',
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
            shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
          ),
        ),
      ],
    );
  }
}
