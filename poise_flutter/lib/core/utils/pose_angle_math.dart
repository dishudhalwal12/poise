import 'dart:convert';
import 'dart:math' as math;

import '../constants/pose_constants.dart';

/// Pure-Dart geometry helpers for comparing 8 human body joint angles.
class PoseAngleMath {
  PoseAngleMath._();

  /// Computes the interior angle (0°–180°) at vertex [b] formed by rays b→a and b→c.
  ///
  /// Returns `0.0` for degenerate or non-finite inputs (never `NaN`).
  static double angleDegrees(
    double ax,
    double ay,
    double bx,
    double by,
    double cx,
    double cy,
  ) {
    if (!ax.isFinite ||
        !ay.isFinite ||
        !bx.isFinite ||
        !by.isFinite ||
        !cx.isFinite ||
        !cy.isFinite) {
      return 0;
    }

    final v1x = ax - bx;
    final v1y = ay - by;
    final v2x = cx - bx;
    final v2y = cy - by;

    final mag1 = math.sqrt(v1x * v1x + v1y * v1y);
    final mag2 = math.sqrt(v2x * v2x + v2y * v2y);
    if (!mag1.isFinite || !mag2.isFinite || mag1 < 1e-6 || mag2 < 1e-6) {
      return 0;
    }

    final cosTheta = ((v1x * v2x + v1y * v2y) / (mag1 * mag2)).clamp(-1.0, 1.0);
    final degrees = math.acos(cosTheta) * (180.0 / math.pi);
    return degrees.isFinite ? degrees : 0;
  }

  /// Parses a JSON string of target joint angles into a typed map.
  ///
  /// Ignores non-numeric, non-finite, or out-of-range (`< 0` or `> 180`) values.
  static Map<String, double> parseAnglesJson(String anglesJson) {
    try {
      final decoded = jsonDecode(anglesJson);
      if (decoded is! Map<String, dynamic>) return const {};
      final result = <String, double>{};
      for (final joint in PoseConstants.trackedJoints) {
        final raw = decoded[joint];
        if (raw is num) {
          final value = raw.toDouble();
          if (value.isFinite && value >= 0 && value <= 180) {
            result[joint] = value;
          }
        }
      }
      return result;
    } catch (_) {
      return const {};
    }
  }

  /// Encodes a joint angle map as rounded JSON for compact server storage.
  static String encodeAnglesJson(Map<String, double> angles) {
    final rounded = <String, double>{
      for (final entry in angles.entries)
        if (entry.value.isFinite)
          entry.key: double.parse(
            entry.value.clamp(0.0, 180.0).toStringAsFixed(1),
          ),
    };
    return jsonEncode(rounded);
  }

  /// Computes a 0–100% similarity score comparing [detected] against [target].
  ///
  /// Only finite joints present in both maps (meaning their landmark likelihood
  /// passed the 0.6 filter on-device) contribute to the score. Never returns `NaN`.
  static double computeMatchScore({
    required Map<String, double> target,
    required Map<String, double> detected,
    double maxToleranceDegrees = 45.0,
  }) {
    if (target.isEmpty ||
        detected.isEmpty ||
        !maxToleranceDegrees.isFinite ||
        maxToleranceDegrees <= 0) {
      return 0;
    }

    var compared = 0;
    var similaritySum = 0.0;

    for (final joint in PoseConstants.trackedJoints) {
      final expected = target[joint];
      final actual = detected[joint];
      if (expected == null || actual == null) continue;
      if (!expected.isFinite || !actual.isFinite) continue;

      final diff = (expected - actual).abs();
      final jointSimilarity = (1.0 - (diff / maxToleranceDegrees)).clamp(
        0.0,
        1.0,
      );
      similaritySum += jointSimilarity;
      compared++;
    }

    if (compared == 0) return 0;
    final score = (similaritySum / compared) * 100.0;
    return score.isFinite ? score.clamp(0.0, 100.0) : 0;
  }

  /// Returns a short coaching tip identifying the joint furthest from target.
  static String? coachingHint({
    required Map<String, double> target,
    required Map<String, double> detected,
  }) {
    String? worstJoint;
    var worstDiff = 0.0;

    for (final joint in PoseConstants.trackedJoints) {
      final expected = target[joint];
      final actual = detected[joint];
      if (expected == null || actual == null) continue;
      if (!expected.isFinite || !actual.isFinite) continue;

      final diff = (expected - actual).abs();
      if (diff > worstDiff) {
        worstDiff = diff;
        worstJoint = joint;
      }
    }

    if (worstJoint == null || worstDiff < 12.0) return null;
    final label = _humanJointName(worstJoint);
    return 'Adjust $label (${worstDiff.round()}° off)';
  }

  static String _humanJointName(String key) {
    return switch (key) {
      'leftShoulder' => 'left shoulder',
      'rightShoulder' => 'right shoulder',
      'leftElbow' => 'left elbow',
      'rightElbow' => 'right elbow',
      'leftHip' => 'left hip',
      'rightHip' => 'right hip',
      'leftKnee' => 'left knee',
      'rightKnee' => 'right knee',
      _ => key,
    };
  }
}

/// Stateful 3-frame debounce tracker for locking a pose match once the score
/// stays at or above [thresholdPercent] for [requiredFrames] consecutive frames.
class PoseMatchDebouncer {
  PoseMatchDebouncer({
    this.thresholdPercent = PoseConstants.matchThresholdPercent,
    this.requiredFrames = PoseConstants.requiredConsecutiveFrames,
  });

  final double thresholdPercent;
  final int requiredFrames;

  int _consecutiveFrames = 0;
  bool _isLocked = false;

  int get consecutiveFrames => _consecutiveFrames;
  bool get isLocked => _isLocked;

  /// Records a new frame [scorePercent]. Returns `true` only on the transition
  /// from unlocked → locked (useful for triggering a single haptic pulse).
  bool update(double scorePercent) {
    final safeScore = scorePercent.isFinite ? scorePercent : 0.0;
    if (safeScore >= thresholdPercent) {
      _consecutiveFrames = (_consecutiveFrames + 1).clamp(0, requiredFrames);
    } else {
      _consecutiveFrames = 0;
    }

    final wasLocked = _isLocked;
    _isLocked = _consecutiveFrames >= requiredFrames;
    return _isLocked && !wasLocked;
  }

  /// Clears lock state (e.g. when switching templates or losing frame tracking).
  void reset() {
    _consecutiveFrames = 0;
    _isLocked = false;
  }
}
