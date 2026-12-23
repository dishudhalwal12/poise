// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/theme/poise_theme.dart';
import '../core/utils/pose_detection_frame.dart';

/// Draws the live ML Kit detected pose skeleton directly over `CameraPreview`.
///
/// Color-codes joints and connecting bones dynamically against [targetAngles]:
/// - **Green (`#40D648`)**: within 15° of reference pose
/// - **Amber (`#FFC978`)**: 15°–30° off target
/// - **Red/Coral (`#FF6B6B`)**: > 30° off target
class PoseSkeletonPainter extends CustomPainter {
  PoseSkeletonPainter({
    required this.frame,
    required this.targetAngles,
  });

  final PoseDetectionFrame frame;
  final Map<String, double> targetAngles;

  static const _boneConnections = <(String, String, String?)>[
    // Torso
    ('leftShoulder', 'rightShoulder', null),
    ('leftHip', 'rightHip', null),
    ('leftShoulder', 'leftHip', 'leftHip'),
    ('rightShoulder', 'rightHip', 'rightHip'),
    // Left arm
    ('leftShoulder', 'leftElbow', 'leftShoulder'),
    ('leftElbow', 'leftWrist', 'leftElbow'),
    // Right arm
    ('rightShoulder', 'rightElbow', 'rightShoulder'),
    ('rightElbow', 'rightWrist', 'rightElbow'),
    // Left leg
    ('leftHip', 'leftKnee', 'leftKnee'),
    ('leftKnee', 'leftAnkle', 'leftKnee'),
    // Right leg
    ('rightHip', 'rightKnee', 'rightKnee'),
    ('rightKnee', 'rightAnkle', 'rightKnee'),
  ];

  Color _colorForJoint(String? jointKey) {
    if (jointKey == null) return Colors.white.withValues(alpha: 0.72);
    final expected = targetAngles[jointKey];
    final actual = frame.angles[jointKey];
    if (expected == null || actual == null) {
      return Colors.white.withValues(alpha: 0.65);
    }
    final diff = (expected - actual).abs();
    if (diff <= 15.0) return PoiseColors.success;
    if (diff <= 30.0) return PoiseColors.warning;
    return const Color(0xFFFF6B6B);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final landmarks = frame.landmarks;
    if (landmarks.isEmpty) return;

    Offset toCanvas(DetectedJointPoint p) =>
        Offset(p.x * size.width, p.y * size.height);

    // Draw bones with subtle outer glow for legibility over bright camera frames.
    for (final (fromKey, toKey, jointKey) in _boneConnections) {
      final a = landmarks[fromKey];
      final b = landmarks[toKey];
      if (a == null || b == null) continue;

      final p1 = toCanvas(a);
      final p2 = toCanvas(b);
      final color = _colorForJoint(jointKey);

      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = color.withValues(alpha: 0.28)
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = color
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round,
      );
    }

    // Draw head indicator if nose is confident.
    final nose = landmarks['nose'];
    if (nose != null) {
      final headCenter = toCanvas(nose);
      canvas.drawCircle(
        headCenter,
        14,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
    }

    // Draw joint dots.
    for (final entry in landmarks.entries) {
      if (entry.key == 'nose') continue;
      final pt = toCanvas(entry.value);
      final color = _colorForJoint(entry.key);

      canvas.drawCircle(
        pt,
        8.5,
        Paint()..color = color.withValues(alpha: 0.26),
      );
      canvas.drawCircle(
        pt,
        4.4,
        Paint()..color = color,
      );
      canvas.drawCircle(
        pt,
        4.4,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant PoseSkeletonPainter oldDelegate) =>
      oldDelegate.frame != frame || oldDelegate.targetAngles != targetAngles;
}
