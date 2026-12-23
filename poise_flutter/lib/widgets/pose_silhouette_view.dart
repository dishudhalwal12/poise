// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/theme/poise_theme.dart';

/// Renders either an uploaded reference photo URL or a crisp built-in vector
/// silhouette for seeded `builtin://` community pose templates.
class PoseSilhouetteView extends StatelessWidget {
  const PoseSilhouetteView({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.accentColor = PoiseColors.accent,
  });

  final String imageUrl;
  final BoxFit fit;
  final Alignment alignment;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.startsWith('builtin://')) {
      final poseKey = imageUrl.replaceFirst('builtin://', '');
      return DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B1B24), Color(0xFF111116)],
          ),
        ),
        child: CustomPaint(
          painter: _PoseBlueprintPainter(
            poseKey: poseKey,
            accentColor: accentColor,
          ),
          child: const SizedBox.expand(),
        ),
      );
    }

    return Image.network(
      imageUrl,
      fit: fit,
      alignment: alignment,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return Container(
          color: PoiseColors.surfaceElevated,
          alignment: Alignment.center,
          child: const CircularProgressIndicator(
            strokeWidth: 2,
            color: PoiseColors.accent,
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: PoiseColors.surfaceElevated,
          alignment: Alignment.center,
          child: const Icon(
            Icons.broken_image_outlined,
            color: PoiseColors.inkMuted,
            size: 32,
          ),
        );
      },
    );
  }
}

class _PoseBlueprintPainter extends CustomPainter {
  _PoseBlueprintPainter({
    required this.poseKey,
    required this.accentColor,
  });

  final String poseKey;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle studio grid lines.
    final gridPaint = Paint()
      ..color = PoiseColors.border.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    const steps = 4;
    for (var i = 1; i < steps; i++) {
      final x = size.width * i / steps;
      final y = size.height * i / steps;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final p = _landmarksFor(poseKey, size);
    final bonePaint = Paint()
      ..color = PoiseColors.inkPrimary.withValues(alpha: 0.85)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final jointPaint = Paint()..color = accentColor;
    final jointHalo = Paint()
      ..color = accentColor.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    const pairs = [
      ['lShoulder', 'rShoulder'],
      ['lShoulder', 'lElbow'],
      ['lElbow', 'lWrist'],
      ['rShoulder', 'rElbow'],
      ['rElbow', 'rWrist'],
      ['lShoulder', 'lHip'],
      ['rShoulder', 'rHip'],
      ['lHip', 'rHip'],
      ['lHip', 'lKnee'],
      ['lKnee', 'lAnkle'],
      ['rHip', 'rKnee'],
      ['rKnee', 'rAnkle'],
      ['neck', 'midShoulder'],
    ];

    final midShoulder = Offset(
      (p['lShoulder']!.dx + p['rShoulder']!.dx) / 2,
      (p['lShoulder']!.dy + p['rShoulder']!.dy) / 2,
    );
    p['midShoulder'] = midShoulder;

    for (final pair in pairs) {
      final a = p[pair[0]];
      final b = p[pair[1]];
      if (a != null && b != null) {
        canvas.drawLine(a, b, bonePaint);
      }
    }

    // Head circle.
    final head = p['head']!;
    canvas.drawCircle(
      head,
      size.shortestSide * 0.085,
      Paint()
        ..color = PoiseColors.inkPrimary.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Highlighted tracked joints.
    for (final key in const [
      'lShoulder',
      'rShoulder',
      'lElbow',
      'rElbow',
      'lHip',
      'rHip',
      'lKnee',
      'rKnee',
    ]) {
      final pt = p[key]!;
      canvas.drawCircle(pt, 7, jointHalo);
      canvas.drawCircle(pt, 3.2, jointPaint);
    }
  }

  Map<String, Offset> _landmarksFor(String key, Size s) {
    Offset pt(double x, double y) => Offset(s.width * x, s.height * y);

    switch (key) {
      case 'victory_reach':
        return {
          'head': pt(0.50, 0.22),
          'neck': pt(0.50, 0.29),
          'lShoulder': pt(0.39, 0.34),
          'rShoulder': pt(0.61, 0.34),
          'lElbow': pt(0.31, 0.22),
          'rElbow': pt(0.69, 0.22),
          'lWrist': pt(0.24, 0.11),
          'rWrist': pt(0.76, 0.11),
          'lHip': pt(0.43, 0.56),
          'rHip': pt(0.57, 0.56),
          'lKnee': pt(0.40, 0.72),
          'rKnee': pt(0.60, 0.72),
          'lAnkle': pt(0.37, 0.87),
          'rAnkle': pt(0.63, 0.87),
        };
      case 'over_shoulder':
        return {
          'head': pt(0.46, 0.20),
          'neck': pt(0.48, 0.28),
          'lShoulder': pt(0.39, 0.33),
          'rShoulder': pt(0.60, 0.36),
          'lElbow': pt(0.33, 0.47),
          'rElbow': pt(0.66, 0.50),
          'lWrist': pt(0.40, 0.56),
          'rWrist': pt(0.61, 0.62),
          'lHip': pt(0.42, 0.56),
          'rHip': pt(0.57, 0.57),
          'lKnee': pt(0.42, 0.73),
          'rKnee': pt(0.61, 0.72),
          'lAnkle': pt(0.43, 0.88),
          'rAnkle': pt(0.58, 0.87),
        };
      case 'street_stride':
        return {
          'head': pt(0.52, 0.19),
          'neck': pt(0.51, 0.27),
          'lShoulder': pt(0.40, 0.33),
          'rShoulder': pt(0.62, 0.34),
          'lElbow': pt(0.33, 0.46),
          'rElbow': pt(0.69, 0.45),
          'lWrist': pt(0.30, 0.59),
          'rWrist': pt(0.74, 0.55),
          'lHip': pt(0.44, 0.56),
          'rHip': pt(0.58, 0.56),
          'lKnee': pt(0.35, 0.71),
          'rKnee': pt(0.65, 0.72),
          'lAnkle': pt(0.28, 0.86),
          'rAnkle': pt(0.71, 0.88),
        };
      case 'editorial_lean':
        return {
          'head': pt(0.55, 0.20),
          'neck': pt(0.53, 0.28),
          'lShoulder': pt(0.42, 0.34),
          'rShoulder': pt(0.63, 0.33),
          'lElbow': pt(0.35, 0.48),
          'rElbow': pt(0.74, 0.43),
          'lWrist': pt(0.38, 0.62),
          'rWrist': pt(0.64, 0.52),
          'lHip': pt(0.43, 0.56),
          'rHip': pt(0.58, 0.55),
          'lKnee': pt(0.37, 0.70),
          'rKnee': pt(0.57, 0.73),
          'lAnkle': pt(0.43, 0.86),
          'rAnkle': pt(0.56, 0.88),
        };
      case 'studio_frame':
        return {
          'head': pt(0.50, 0.22),
          'neck': pt(0.50, 0.30),
          'lShoulder': pt(0.38, 0.35),
          'rShoulder': pt(0.62, 0.35),
          'lElbow': pt(0.26, 0.31),
          'rElbow': pt(0.74, 0.31),
          'lWrist': pt(0.36, 0.17),
          'rWrist': pt(0.64, 0.17),
          'lHip': pt(0.43, 0.57),
          'rHip': pt(0.57, 0.57),
          'lKnee': pt(0.42, 0.73),
          'rKnee': pt(0.58, 0.73),
          'lAnkle': pt(0.41, 0.88),
          'rAnkle': pt(0.59, 0.88),
        };
      case 'power_stance':
      default:
        return {
          'head': pt(0.50, 0.20),
          'neck': pt(0.50, 0.28),
          'lShoulder': pt(0.38, 0.33),
          'rShoulder': pt(0.62, 0.33),
          'lElbow': pt(0.28, 0.45),
          'rElbow': pt(0.72, 0.45),
          'lWrist': pt(0.40, 0.54),
          'rWrist': pt(0.60, 0.54),
          'lHip': pt(0.42, 0.56),
          'rHip': pt(0.58, 0.56),
          'lKnee': pt(0.36, 0.72),
          'rKnee': pt(0.64, 0.72),
          'lAnkle': pt(0.33, 0.88),
          'rAnkle': pt(0.67, 0.88),
        };
    }
  }

  @override
  bool shouldRepaint(covariant _PoseBlueprintPainter oldDelegate) =>
      oldDelegate.poseKey != poseKey || oldDelegate.accentColor != accentColor;
}
