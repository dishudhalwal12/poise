import 'dart:convert';

/// Shared constants for Poise templates, pose matching, and camera throttling.
class PoseConstants {
  PoseConstants._();

  static const List<String> categories = [
    'All',
    'Editorial',
    'Portrait',
    'Street',
    'Fitness',
    'Couple',
  ];

  static const List<String> uploadCategories = [
    'Editorial',
    'Portrait',
    'Street',
    'Fitness',
    'Couple',
  ];

  /// The 8 joint angles evaluated during live pose matching.
  static const List<String> trackedJoints = [
    'leftShoulder',
    'rightShoulder',
    'leftElbow',
    'rightElbow',
    'leftHip',
    'rightHip',
    'leftKnee',
    'rightKnee',
  ];

  /// Fallback neutral standing angles used when uploading a template on web
  /// (where on-device ML Kit cannot inspect the file before camera capture).
  static String defaultStandingAnglesJson() => jsonEncode({
    'leftShoulder': 30.0,
    'rightShoulder': 30.0,
    'leftElbow': 160.0,
    'rightElbow': 160.0,
    'leftHip': 172.0,
    'rightHip': 172.0,
    'leftKnee': 175.0,
    'rightKnee': 175.0,
  });

  // Feature 2 thresholds (shared early as single source of truth).
  static const double minLandmarkLikelihood = 0.6;
  static const double matchThresholdPercent = 85.0;
  static const int requiredConsecutiveFrames = 3;
  static const Duration mlThrottleInterval = Duration(milliseconds: 180);
  static const Duration sensorThrottleInterval = Duration(milliseconds: 100);
}
