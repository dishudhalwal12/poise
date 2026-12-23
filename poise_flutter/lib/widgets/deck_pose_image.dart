// ignore_for_file: deprecated_member_use
import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/poise_theme.dart';
import '../providers/pose_deck_provider.dart';
import 'pose_silhouette_view.dart';

/// Renders a [DeckPoseItem] image from local memory bytes or a Serverpod /
/// `builtin://` URL.
class DeckPoseImage extends StatelessWidget {
  const DeckPoseImage({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
    this.accentColor = PoiseColors.purpleHi,
  });

  final DeckPoseItem item;
  final BoxFit fit;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    if (item.localBytes != null) {
      return Image.memory(
        item.localBytes!,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }

    if (item.localFilePath != null && item.localFilePath!.isNotEmpty) {
      return Image.file(
        File(item.localFilePath!),
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => _placeholder(),
      );
    }

    if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
      return PoseSilhouetteView(
        imageUrl: item.imageUrl!,
        fit: fit,
        accentColor: accentColor,
      );
    }

    return _placeholder();
  }

  Widget _placeholder() {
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
