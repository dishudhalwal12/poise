import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Locally captured shot produced by the Live Pose Matcher Camera.
///
/// Ready to be passed straight to Feature 4 (Compress → Upload → Publish).
class CapturedPoseShot {
  const CapturedPoseShot({
    required this.bytes,
    required this.matchScore,
    required this.templateTitle,
    required this.capturedAt,
    this.templateId,
    this.localFilePath,
    this.wasLevel = false,
  });

  final Uint8List bytes;
  final double matchScore;
  final String templateTitle;
  final DateTime capturedAt;
  final int? templateId;
  final String? localFilePath;
  final bool wasLevel;
}

/// Holds captured shots from the current session before publishing.
final capturedShotsProvider =
    NotifierProvider<CapturedShotsNotifier, List<CapturedPoseShot>>(
      CapturedShotsNotifier.new,
    );

class CapturedShotsNotifier extends Notifier<List<CapturedPoseShot>> {
  @override
  List<CapturedPoseShot> build() => const [];

  void addShot(CapturedPoseShot shot) {
    state = [shot, ...state];
  }

  void clear() {
    state = const [];
  }
}
