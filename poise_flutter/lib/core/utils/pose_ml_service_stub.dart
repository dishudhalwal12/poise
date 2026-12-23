import 'dart:typed_data';

import '../constants/pose_constants.dart';
import 'pose_detection_frame.dart';

/// Web/unsupported platform implementation that keeps the Serverpod App Studio
/// preview running cleanly without crashing on native ML Kit plugins.
class PoseMlService {
  /// Always returns `false` on web.
  static bool get isSupported => false;

  /// Returns `null` on web (caller can fall back to default angles when needed).
  static Future<String?> extractAnglesOrNullFromFile(String filePath) async {
    return null;
  }

  /// Returns fallback neutral angles on web.
  static Future<String> extractAnglesJsonFromFile(String filePath) async {
    return PoseConstants.defaultStandingAnglesJson();
  }

  /// Returns `null` on web (no live ML Kit frame analysis).
  static Future<Map<String, double>?> detectAnglesFromCameraFrame({
    required Uint8List bytes,
    required int width,
    required int height,
    required int bytesPerRow,
    required int rotationDegrees,
    required int rawFormat,
    bool isFrontCamera = false,
  }) async {
    return null;
  }

  /// Returns `null` on web (no live ML Kit skeleton landmarks).
  static Future<PoseDetectionFrame?> detectFrameFromCameraFrame({
    required Uint8List bytes,
    required int width,
    required int height,
    required int bytesPerRow,
    required int rotationDegrees,
    required int rawFormat,
    bool isFrontCamera = false,
  }) async {
    return null;
  }

  static Future<void> disposeStreamDetector() async {}
}
