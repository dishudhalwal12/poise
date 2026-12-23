/// Pure-Dart representation of a single live ML Kit pose detection frame.
///
/// Kept free of native ML Kit imports so Web builds remain completely safe.
class DetectedJointPoint {
  const DetectedJointPoint({
    required this.x,
    required this.y,
    required this.likelihood,
  });

  /// Normalized horizontal coordinate in `[0.0, 1.0]` after rotation/mirroring.
  final double x;

  /// Normalized vertical coordinate in `[0.0, 1.0]` after rotation/mirroring.
  final double y;

  /// ML Kit confidence score in `[0.0, 1.0]`.
  final double likelihood;
}

class PoseDetectionFrame {
  const PoseDetectionFrame({
    required this.angles,
    required this.landmarks,
  });

  /// Measured joint angles (only landmarks passing `likelihood >= 0.6`).
  final Map<String, double> angles;

  /// Normalized body landmarks keyed by joint name (e.g. `leftShoulder`).
  final Map<String, DetectedJointPoint> landmarks;
}
