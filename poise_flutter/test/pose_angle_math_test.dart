import 'package:flutter_test/flutter_test.dart';
import 'package:poise/core/utils/pose_angle_math.dart';

void main() {
  group('PoseAngleMath', () {
    const samplePose = <String, double>{
      'leftShoulder': 35.0,
      'rightShoulder': 35.0,
      'leftElbow': 115.0,
      'rightElbow': 115.0,
      'leftHip': 170.0,
      'rightHip': 170.0,
      'leftKnee': 175.0,
      'rightKnee': 175.0,
    };

    test('exact match returns 100%', () {
      final score = PoseAngleMath.computeMatchScore(
        target: samplePose,
        detected: samplePose,
      );
      expect(score, closeTo(100.0, 0.001));
    });

    test('occluded/missing landmarks are ignored without lowering score', () {
      final partialDetected = <String, double>{
        'leftShoulder': 35.0,
        'rightShoulder': 35.0,
        'leftElbow': 115.0,
      };
      final score = PoseAngleMath.computeMatchScore(
        target: samplePose,
        detected: partialDetected,
      );
      expect(score, closeTo(100.0, 0.001));
    });

    test('empty, NaN, and Infinity inputs safely return 0 (never NaN)', () {
      expect(
        PoseAngleMath.computeMatchScore(target: const {}, detected: samplePose),
        0,
      );
      expect(
        PoseAngleMath.computeMatchScore(target: samplePose, detected: const {}),
        0,
      );
      expect(
        PoseAngleMath.computeMatchScore(
          target: samplePose,
          detected: const {
            'leftShoulder': double.nan,
            'rightShoulder': double.infinity,
          },
        ),
        0,
      );
      expect(
        PoseAngleMath.angleDegrees(
          double.nan,
          0,
          0,
          0,
          1,
          0,
        ),
        0,
      );
      expect(
        PoseAngleMath.angleDegrees(0, 0, 0, 0, 0, 0),
        0,
      );
    });

    test('parseAnglesJson rejects non-finite and out-of-range values', () {
      final parsed = PoseAngleMath.parseAnglesJson(
        '{"leftShoulder": 42.5, "rightShoulder": -10, "leftElbow": 250, "rightElbow": "bad"}',
      );
      expect(parsed, {'leftShoulder': 42.5});
    });

    test('angleDegrees calculates right angle accurately', () {
      final angle = PoseAngleMath.angleDegrees(1, 0, 0, 0, 0, 1);
      expect(angle, closeTo(90.0, 0.001));
    });
  });

  group('PoseMatchDebouncer', () {
    test('locks only after 3 consecutive frames >= 85% and pulses once', () {
      final debouncer = PoseMatchDebouncer(
        thresholdPercent: 85.0,
        requiredFrames: 3,
      );

      expect(debouncer.update(86), isFalse);
      expect(debouncer.consecutiveFrames, 1);
      expect(debouncer.isLocked, isFalse);

      expect(debouncer.update(90), isFalse);
      expect(debouncer.consecutiveFrames, 2);
      expect(debouncer.isLocked, isFalse);

      // 3rd consecutive frame transitions unlocked -> locked (pulse = true).
      expect(debouncer.update(88), isTrue);
      expect(debouncer.consecutiveFrames, 3);
      expect(debouncer.isLocked, isTrue);

      // Subsequent high frames stay locked without re-triggering haptic pulse.
      expect(debouncer.update(92), isFalse);
      expect(debouncer.isLocked, isTrue);
    });

    test('resets when score drops below threshold or on manual reset', () {
      final debouncer = PoseMatchDebouncer();
      debouncer.update(90);
      debouncer.update(91);
      expect(debouncer.consecutiveFrames, 2);

      debouncer.update(72);
      expect(debouncer.consecutiveFrames, 0);
      expect(debouncer.isLocked, isFalse);

      debouncer.update(90);
      debouncer.reset();
      expect(debouncer.consecutiveFrames, 0);
      expect(debouncer.isLocked, isFalse);
    });

    test('handles NaN score safely by resetting lock', () {
      final debouncer = PoseMatchDebouncer();
      debouncer.update(92);
      expect(debouncer.update(double.nan), isFalse);
      expect(debouncer.consecutiveFrames, 0);
      expect(debouncer.isLocked, isFalse);
    });
  });
}
