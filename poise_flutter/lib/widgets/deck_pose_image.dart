// ignore_for_file: deprecated_member_use
import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/theme/poise_theme.dart';
import '../providers/pose_deck_provider.dart';
import 'pose_silhouette_view.dart';

Widget _placeholderImage() {
  return Container(
    color: PoiseColors.surfaceElevated,
    alignment: Alignment.center,
    child: const Icon(
      Icons.image_outlined,
      color: PoiseColors.inkMuted,
      size: 36,
    ),
  );
}

/// Renders the source image for [item] with the given fit/alignment.
/// Memory bytes win, then the copied local file, then the remote URL.
Widget poseSourceImage(
  DeckPoseItem item, {
  required BoxFit fit,
  Alignment alignment = Alignment.center,
  Color accentColor = PoiseColors.purpleHi,
}) {
  if (item.localBytes != null) {
    return Image.memory(
      item.localBytes!,
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _placeholderImage(),
    );
  }

  if (item.localFilePath != null && item.localFilePath!.isNotEmpty) {
    return Image.file(
      File(item.localFilePath!),
      fit: fit,
      alignment: alignment,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => _placeholderImage(),
    );
  }

  if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
    return PoseSilhouetteView(
      imageUrl: item.imageUrl!,
      fit: fit,
      alignment: alignment,
      accentColor: accentColor,
    );
  }

  return _placeholderImage();
}

/// Renders a [DeckPoseItem] image from local memory bytes or a Serverpod /
/// `builtin://` URL.
class DeckPoseImage extends StatelessWidget {
  const DeckPoseImage({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.accentColor = PoiseColors.purpleHi,
  });

  final DeckPoseItem item;
  final BoxFit fit;
  final Alignment alignment;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return poseSourceImage(
      item,
      fit: fit,
      alignment: alignment,
      accentColor: accentColor,
    );
  }
}

/// Full-pose rendering for inspected/lined-up views (feed card, detail
/// hero): the sharp foreground image is `BoxFit.contain` so the whole
/// pose is always visible, over a blurred+dimmed cover backdrop of the
/// same photo so tall/wide images still fill the rounded frame edge to
/// edge with no harsh letterbox bars.
class PoseFullImage extends StatelessWidget {
  const PoseFullImage({
    super.key,
    required this.item,
    this.borderRadius = 28,
    this.accentColor = PoiseColors.purpleHi,
  });

  final DeckPoseItem item;
  final double borderRadius;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: poseSourceImage(
              item,
              fit: BoxFit.cover,
              accentColor: accentColor,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(color: Color(0x88121214)),
          ),
          poseSourceImage(
            item,
            fit: BoxFit.contain,
            accentColor: accentColor,
          ),
        ],
      ),
    );
  }
}

/// Reusable 40/42px circular outline icon button matching `.circle-btn`.
class PoiseCircleButton extends StatelessWidget {
  const PoiseCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 42,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: PoiseColors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: PoiseColors.border),
          ),
          child: Icon(icon, size: 19, color: Colors.white),
        ),
      ),
    );
  }
}
