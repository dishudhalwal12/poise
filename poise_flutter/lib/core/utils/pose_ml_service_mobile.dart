import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../constants/pose_constants.dart';
import 'pose_angle_math.dart';

/// Native Android/iOS ML Kit Pose Detection service.
///
/// Uses:
/// - `PoseDetectionMode.single` + `PoseDetectionModel.accurate` for reference photos
/// - `PoseDetectionMode.stream` + `PoseDetectionModel.base` for real-time camera frames
class PoseMlService {
  static PoseDetector? _streamDetector;

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  /// Extracts the 8 tracked joint angles from a static image file path.
  ///
  /// Returns `null` when no person or confident joint landmarks are detected so
  /// the UI can display a clear, user-friendly error message.
  static Future<String?> extractAnglesOrNullFromFile(String filePath) async {
    if (!isSupported) return null;

    final detector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.single,
        model: PoseDetectionModel.accurate,
      ),
    );

    try {
      final inputImage = InputImage.fromFilePath(filePath);
      final poses = await detector.processImage(inputImage);
      if (poses.isEmpty) return null;

      final angles = _extractEightAngles(poses.first);
      if (angles.isEmpty) return null;

      return PoseAngleMath.encodeAnglesJson(angles);
    } finally {
      await detector.close();
    }
  }

  /// Convenience wrapper returning default standing angles if detection fails.
  static Future<String> extractAnglesJsonFromFile(String filePath) async {
    return await extractAnglesOrNullFromFile(filePath) ??
        PoseConstants.defaultStandingAnglesJson();
  }

  /// Processes a single camera frame and returns detected joint angles whose
  /// landmarks meet `likelihood >= 0.6`.
  static Future<Map<String, double>?> detectAnglesFromCameraFrame({
    required Uint8List bytes,
    required int width,
    required int height,
    required int bytesPerRow,
    required int rotationDegrees,
    required int rawFormat,
  }) async {
    if (!isSupported) return null;

    final format = InputImageFormatValue.fromRawValue(rawFormat);
    if (format == null) return null;

    final rotation =
        InputImageRotationValue.fromRawValue(rotationDegrees) ??
        InputImageRotation.rotation0deg;

    final inputImage = InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: Size(width.toDouble(), height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: bytesPerRow,
      ),
    );

    final detector = _streamDetector ??= PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.base,
      ),
    );

    final poses = await detector.processImage(inputImage);
    if (poses.isEmpty) return null;

    final angles = _extractEightAngles(poses.first);
    return angles.isEmpty ? null : angles;
  }

  static Future<void> disposeStreamDetector() async {
    final detector = _streamDetector;
    _streamDetector = null;
    if (detector != null) {
      await detector.close();
    }
  }

  static Map<String, double> _extractEightAngles(Pose pose) {
    final lm = pose.landmarks;
    final out = <String, double>{};

    void measure(
      String key,
      PoseLandmarkType aType,
      PoseLandmarkType bType,
      PoseLandmarkType cType,
    ) {
      final a = lm[aType];
      final b = lm[bType];
      final c = lm[cType];
      if (a == null || b == null || c == null) return;
      if (a.likelihood < PoseConstants.minLandmarkLikelihood ||
          b.likelihood < PoseConstants.minLandmarkLikelihood ||
          c.likelihood < PoseConstants.minLandmarkLikelihood) {
        return;
      }
      final angle = PoseAngleMath.angleDegrees(a.x, a.y, b.x, b.y, c.x, c.y);
      if (angle.isFinite && angle >= 0 && angle <= 180) {
        out[key] = angle;
      }
    }

    // Upper body
    measure(
      'leftShoulder',
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
    );
    measure(
      'rightShoulder',
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
    );
    measure(
      'leftElbow',
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
    );
    measure(
      'rightElbow',
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );

    // Lower body
    measure(
      'leftHip',
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
    );
    measure(
      'rightHip',
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
    );
    measure(
      'leftKnee',
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
    );
    measure(
      'rightKnee',
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
    );

    return out;
  }
}
