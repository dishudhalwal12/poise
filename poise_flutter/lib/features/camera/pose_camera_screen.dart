import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:poise_client/poise_client.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/constants/pose_constants.dart';
import '../../core/theme/poise_theme.dart';
import '../../core/utils/pose_angle_math.dart';
import '../../core/utils/pose_detection_frame.dart';
import '../../core/utils/pose_ml_service.dart';
import '../../providers/captured_shot_provider.dart';
import '../../providers/pose_deck_provider.dart';
import '../../widgets/match_score_badge.dart';
import '../../widgets/pose_silhouette_view.dart';
import '../../widgets/pose_skeleton_painter.dart';
import '../../widgets/tilt_level_indicator.dart';
import '../leaderboard/publish_match_sheet.dart';

/// Live Pose Matcher Camera & Tilt Leveler.
///
/// Overlays a community [PoseTemplate], a teammate-flow [DeckPoseItem], or a
/// local gallery photo at adjustable opacity over the live camera stream. Runs
/// ML Kit pose detection (`stream` / `base`) with an `_isBusy` lock and 180ms
/// throttle, monitors accelerometer tilt at 100ms, and triggers a green tick +
/// haptic pulse when match >= 85% for 3 consecutive frames (and phone is level
/// when an accelerometer is present).
class PoseCameraScreen extends ConsumerStatefulWidget {
  const PoseCameraScreen({
    super.key,
    this.template,
    this.deckItem,
    this.initialOpacity,
    this.onCaptured,
  });

  final PoseTemplate? template;
  final DeckPoseItem? deckItem;
  final double? initialOpacity;
  final VoidCallback? onCaptured;

  @override
  ConsumerState<PoseCameraScreen> createState() => _PoseCameraScreenState();
}

class _PoseCameraScreenState extends ConsumerState<PoseCameraScreen>
    with WidgetsBindingObserver {
  final _picker = ImagePicker();

  CameraController? _cameraController;
  List<CameraDescription> _cameras = const [];
  int _selectedCameraIndex = 0;

  bool _permissionExplained = false;
  bool _isInitializingCamera = false;
  String? _cameraError;

  // Overlay source: either a template image URL or a local gallery image.
  Uint8List? _localOverlayBytes;
  int? _activeTemplateId;
  late String _activeTitle;
  late Map<String, double> _targetAngles;
  late double _overlayOpacity;
  String? _referenceWarning;
  bool _isExtractingRef = false;

  // Live ML Kit pose matching state.
  bool _isBusy = false;
  DateTime _lastMlRun = DateTime.fromMillisecondsSinceEpoch(0);
  double _matchScore = 0;
  final _debouncer = PoseMatchDebouncer();
  String? _coachingHint;
  PoseDetectionFrame? _liveFrame;
  bool _showSkeleton = true;

  // Accelerometer tilt state (throttled to 100ms).
  StreamSubscription<AccelerometerEvent>? _accelSub;
  DateTime _lastSensorUpdate = DateTime.fromMillisecondsSinceEpoch(0);
  double _tiltDegrees = 0;
  bool _sensorAvailable = false;

  bool _isCapturing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _overlayOpacity = (widget.initialOpacity ?? 0.45).clamp(0.10, 0.80);

    final deckItem = widget.deckItem;
    if (deckItem != null) {
      _activeTemplateId = deckItem.templateId;
      _localOverlayBytes = deckItem.localBytes;
      _activeTitle = deckItem.category != null
          ? 'Recreate · ${deckItem.category}'
          : 'Recreate Pose';
      final parsed = deckItem.anglesJson != null
          ? PoseAngleMath.parseAnglesJson(deckItem.anglesJson!)
          : const <String, double>{};
      if (parsed.isNotEmpty) {
        _targetAngles = parsed;
      } else {
        _targetAngles = PoseAngleMath.parseAnglesJson(
          PoseConstants.defaultStandingAnglesJson(),
        );
        // Extract real 8-joint angles for local deck photos on mobile.
        if (!kIsWeb &&
            PoseMlService.isSupported &&
            deckItem.localFilePath != null) {
          unawaited(_extractAnglesForDeckItem(deckItem));
        }
      }
    } else {
      _activeTemplateId = widget.template?.id;
      _activeTitle = widget.template?.title ?? 'Freeform Pose';
      _targetAngles = widget.template != null
          ? PoseAngleMath.parseAnglesJson(widget.template!.anglesJson)
          : PoseAngleMath.parseAnglesJson(
              PoseConstants.defaultStandingAnglesJson(),
            );
    }
    _startTiltSensor();
  }

  Future<void> _extractAnglesForDeckItem(DeckPoseItem item) async {
    setState(() {
      _isExtractingRef = true;
      _referenceWarning = null;
    });
    try {
      final anglesJson = await PoseMlService.extractAnglesOrNullFromFile(
        item.localFilePath!,
      );
      if (!mounted) return;
      if (anglesJson == null) {
        setState(() {
          _isExtractingRef = false;
          _referenceWarning =
              'No person detected in this reference photo — visual overlay only.';
        });
        return;
      }
      final parsed = PoseAngleMath.parseAnglesJson(anglesJson);
      if (parsed.isEmpty) {
        setState(() {
          _isExtractingRef = false;
          _referenceWarning =
              'Could not measure confident joints — visual overlay only.';
        });
        return;
      }
      ref
          .read(poseDeckProvider.notifier)
          .updateExtractedAngles(
            item.id,
            anglesJson,
          );
      _debouncer.reset();
      setState(() {
        _isExtractingRef = false;
        _targetAngles = parsed;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isExtractingRef = false;
        _referenceWarning =
            'Reference pose analysis skipped — visual overlay still active.';
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accelSub?.cancel();
    _stopAndDisposeCamera();
    PoseMlService.disposeStreamDetector();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      if (controller.value.isStreamingImages) {
        controller.stopImageStream();
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!kIsWeb &&
          PoseMlService.isSupported &&
          !controller.value.isStreamingImages &&
          !_isCapturing) {
        controller.startImageStream(_onCameraFrame);
      }
    }
  }

  void _startTiltSensor() {
    if (kIsWeb) return;
    try {
      _accelSub = accelerometerEventStream().listen(
        (event) {
          final now = DateTime.now();
          if (now.difference(_lastSensorUpdate) <
              PoseConstants.sensorThrottleInterval) {
            return;
          }
          _lastSensorUpdate = now;

          // Compute lateral roll angle in degrees from gravity vector.
          final rollRadians = math.atan2(event.x, event.y);
          final rollDegrees = rollRadians * (180.0 / math.pi);

          if (!mounted) return;
          setState(() {
            _sensorAvailable = true;
            _tiltDegrees = rollDegrees;
          });
        },
        onError: (_) {
          if (!mounted) return;
          setState(() => _sensorAvailable = false);
        },
      );
    } catch (_) {
      _sensorAvailable = false;
    }
  }

  Future<void> _requestAndInitCamera({int? cameraIndex}) async {
    setState(() {
      _permissionExplained = true;
      _isInitializingCamera = true;
      _cameraError = null;
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        throw Exception('No camera detected on this device.');
      }

      final targetIndex =
          cameraIndex ??
          _cameras
              .indexWhere((c) => c.lensDirection == CameraLensDirection.back)
              .clamp(0, _cameras.length - 1);
      _selectedCameraIndex = targetIndex;

      await _stopAndDisposeCamera();

      final controller = CameraController(
        _cameras[targetIndex],
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: kIsWeb
            ? ImageFormatGroup.jpeg
            : (defaultTargetPlatform == TargetPlatform.iOS
                  ? ImageFormatGroup.bgra8888
                  : ImageFormatGroup.nv21),
      );

      await controller.initialize();
      _cameraController = controller;

      if (!kIsWeb && PoseMlService.isSupported) {
        await controller.startImageStream(_onCameraFrame);
      }

      if (!mounted) return;
      setState(() => _isInitializingCamera = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isInitializingCamera = false;
        _cameraError =
            'Camera unavailable or permission denied.\n${e.toString()}';
      });
    }
  }

  Future<void> _stopAndDisposeCamera() async {
    final controller = _cameraController;
    _cameraController = null;
    if (controller == null) return;
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {}
    await controller.dispose();
  }

  Future<void> _flipCamera() async {
    if (_cameras.length < 2) return;
    final nextIndex = (_selectedCameraIndex + 1) % _cameras.length;
    await _requestAndInitCamera(cameraIndex: nextIndex);
  }

  Future<void> _onCameraFrame(CameraImage image) async {
    if (_isBusy || _isCapturing || !mounted) return;

    final now = DateTime.now();
    if (now.difference(_lastMlRun) < PoseConstants.mlThrottleInterval) {
      return;
    }

    _isBusy = true;
    _lastMlRun = now;

    try {
      final camera = _cameras[_selectedCameraIndex];
      final bytes = _concatenatePlanes(image.planes);
      final frame = await PoseMlService.detectFrameFromCameraFrame(
        bytes: bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: image.planes.first.bytesPerRow,
        rotationDegrees: camera.sensorOrientation,
        rawFormat: image.format.raw as int,
        isFrontCamera: camera.lensDirection == CameraLensDirection.front,
      );

      if (!mounted) return;

      if (frame == null || frame.angles.isEmpty) {
        _debouncer.reset();
        setState(() {
          _liveFrame = frame;
          _matchScore = 0;
          _coachingHint = 'Step into frame so all joints are visible';
        });
        return;
      }

      final score = PoseAngleMath.computeMatchScore(
        target: _targetAngles,
        detected: frame.angles,
      );
      final hint = PoseAngleMath.coachingHint(
        target: _targetAngles,
        detected: frame.angles,
      );

      final justLocked = _debouncer.update(score);
      final isLevelNow = !_sensorAvailable || _tiltDegrees.abs() <= 3.0;
      if (justLocked && isLevelNow) {
        await HapticFeedback.heavyImpact();
      } else if (justLocked) {
        await HapticFeedback.lightImpact();
      }

      setState(() {
        _liveFrame = frame;
        _matchScore = score;
        _coachingHint = hint;
      });
    } catch (_) {
      // Ignore transient frame decode issues to keep the preview fluid.
    } finally {
      _isBusy = false;
    }
  }

  Uint8List _concatenatePlanes(List<Plane> planes) {
    final buffer = WriteBuffer();
    for (final plane in planes) {
      buffer.putUint8List(plane.bytes);
    }
    return buffer.done().buffer.asUint8List();
  }

  Future<void> _pickLocalReferenceFromGallery() async {
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      Map<String, double> extractedAngles = _targetAngles;

      if (!kIsWeb && PoseMlService.isSupported) {
        final anglesJson = await PoseMlService.extractAnglesOrNullFromFile(
          picked.path,
        );
        if (anglesJson == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No person detected in that photo. Try a clearer full or half-body pose.',
              ),
            ),
          );
          return;
        }
        final parsed = PoseAngleMath.parseAnglesJson(anglesJson);
        if (parsed.isEmpty) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Could not measure confident joint angles from that photo.',
              ),
            ),
          );
          return;
        }
        extractedAngles = parsed;
      }

      if (!mounted) return;
      _debouncer.reset();
      setState(() {
        _localOverlayBytes = bytes;
        _activeTemplateId = null;
        _activeTitle = 'Gallery Reference';
        _targetAngles = extractedAngles;
        _matchScore = 0;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kIsWeb
                ? 'Local reference overlaid (ML Kit runs on Android/iOS).'
                : 'Loaded local pose with ${extractedAngles.length} tracked joints.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not pick photo: $e')));
    }
  }

  Future<void> _captureShot() async {
    final controller = _cameraController;
    if (controller == null || !controller.value.isInitialized || _isCapturing) {
      return;
    }

    setState(() => _isCapturing = true);
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      final xFile = await controller.takePicture();
      final bytes = await xFile.readAsBytes();
      final shot = CapturedPoseShot(
        bytes: bytes,
        matchScore: _matchScore,
        templateId: _activeTemplateId,
        templateTitle: _activeTitle,
        localFilePath: xFile.path,
        capturedAt: DateTime.now().toUtc(),
        wasLevel: _tiltDegrees.abs() <= 3.0,
      );

      ref.read(capturedShotsProvider.notifier).addShot(shot);
      widget.onCaptured?.call();
      await HapticFeedback.mediumImpact();

      if (!mounted) return;
      await _showCapturedPreviewDialog(shot);

      if (mounted &&
          !kIsWeb &&
          PoseMlService.isSupported &&
          _cameraController != null &&
          !_cameraController!.value.isStreamingImages) {
        await _cameraController!.startImageStream(_onCameraFrame);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Capture failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _isCapturing = false);
      }
    }
  }

  Future<void> _showCapturedPreviewDialog(CapturedPoseShot shot) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: PoiseColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: PoiseColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Image.memory(shot.bytes, fit: BoxFit.cover),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      shot.templateTitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: shot.matchScore >= 85
                          ? PoiseColors.success.withValues(alpha: 0.18)
                          : PoiseColors.accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${shot.matchScore.round()}% Match',
                      style: TextStyle(
                        color: shot.matchScore >= 85
                            ? PoiseColors.success
                            : PoiseColors.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                shot.wasLevel
                    ? 'Horizon locked level! Publish your shot to the community leaderboard.'
                    : 'Captured and saved locally. Publish your shot to the community leaderboard.',
                style: const TextStyle(
                  color: PoiseColors.inkSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.of(dialogContext).pop();
                  final published = await showModalBottomSheet<bool>(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: PoiseColors.surface,
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    builder: (_) => PublishMatchSheet(shot: shot),
                  );
                  if (published == true && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Published to the live Leaderboard!'),
                      ),
                    );
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: PoiseColors.accent,
                  foregroundColor: PoiseColors.accentInk,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.publish_rounded),
                label: const Text(
                  'Publish to Leaderboard',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: PoiseColors.inkPrimary,
                  side: const BorderSide(color: PoiseColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Keep Shooting'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOverlayReference() {
    final remoteUrl = widget.deckItem?.imageUrl ?? widget.template?.imageUrl;
    final child = _localOverlayBytes != null
        ? Image.memory(_localOverlayBytes!, fit: BoxFit.contain)
        : remoteUrl != null && remoteUrl.isNotEmpty
        ? PoseSilhouetteView(
            imageUrl: remoteUrl,
            fit: BoxFit.contain,
            accentColor: _debouncer.isLocked
                ? PoiseColors.success
                : PoiseColors.purpleHi,
          )
        : const SizedBox.shrink();

    return IgnorePointer(
      child: Opacity(opacity: _overlayOpacity, child: child),
    );
  }

  bool get _isFullyLocked =>
      _debouncer.isLocked && (!_sensorAvailable || _tiltDegrees.abs() <= 3.0);

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    final hasCameraReady = controller != null && controller.value.isInitialized;
    final fullyLocked = _isFullyLocked;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (!_permissionExplained)
            _PermissionRationaleView(
              title: _activeTitle,
              onAllow: _requestAndInitCamera,
              onPickGallery: _pickLocalReferenceFromGallery,
              onClose: () => Navigator.of(context).pop(),
            )
          else if (_isInitializingCamera)
            const Center(
              child: CircularProgressIndicator(color: PoiseColors.accent),
            )
          else if (_cameraError != null)
            _CameraErrorView(
              message: _cameraError!,
              onRetry: _requestAndInitCamera,
              onPickGallery: _pickLocalReferenceFromGallery,
            )
          else if (hasCameraReady) ...[
            Center(child: CameraPreview(controller)),
            Positioned.fill(child: _buildOverlayReference()),
            if (_showSkeleton && _liveFrame != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: PoseSkeletonPainter(
                      frame: _liveFrame!,
                      targetAngles: _targetAngles,
                    ),
                  ),
                ),
              ),
          ],

          // Prominent animated Green Tick when pose is locked AND phone is level.
          if (_permissionExplained && hasCameraReady)
            IgnorePointer(
              child: Center(
                child: AnimatedScale(
                  scale: fullyLocked ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  child: AnimatedOpacity(
                    opacity: fullyLocked ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      width: 108,
                      height: 108,
                      decoration: BoxDecoration(
                        color: PoiseColors.success.withValues(alpha: 0.24),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: PoiseColors.success,
                          width: 3.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: PoiseColors.success.withValues(alpha: 0.55),
                            blurRadius: 28,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: PoiseColors.success,
                        size: 62,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Top bar & live HUD.
          if (_permissionExplained)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _GlassIconButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Close camera',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              _activeTitle,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 6),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _GlassIconButton(
                              icon: Icons.photo_library_outlined,
                              tooltip: 'Pick local reference',
                              onPressed: _pickLocalReferenceFromGallery,
                            ),
                            if (_cameras.length > 1) ...[
                              const SizedBox(width: 8),
                              _GlassIconButton(
                                icon: Icons.flip_camera_ios_outlined,
                                tooltip: 'Flip camera',
                                onPressed: _flipCamera,
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_isExtractingRef)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PoiseColors.border),
                        ),
                        child: const Text(
                          'Extracting reference pose angles...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (_referenceWarning != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: PoiseColors.warning.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: PoiseColors.warning.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          _referenceWarning!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: PoiseColors.warning,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (PoseMlService.isSupported)
                      MatchScoreBadge(
                        scorePercent: _matchScore,
                        consecutiveFrames: _debouncer.consecutiveFrames,
                        isLocked:
                            _debouncer.isLocked &&
                            (!_sensorAvailable || _tiltDegrees.abs() <= 3.0),
                        hint:
                            _debouncer.isLocked &&
                                _sensorAvailable &&
                                _tiltDegrees.abs() > 3.0
                            ? 'Pose locked — level phone within ±3°'
                            : _coachingHint,
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PoiseColors.border),
                        ),
                        child: const Text(
                          'Web Preview • Live ML Kit runs on Android / iOS',
                          style: TextStyle(
                            color: PoiseColors.inkSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    TiltLevelIndicator(
                      tiltDegrees: _tiltDegrees,
                      isAvailable: _sensorAvailable,
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () =>
                          setState(() => _showSkeleton = !_showSkeleton),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _showSkeleton
                              ? PoiseColors.success.withValues(alpha: 0.22)
                              : Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: _showSkeleton
                                ? PoiseColors.success
                                : Colors.white24,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.accessibility_new_rounded,
                              size: 14,
                              color: _showSkeleton
                                  ? PoiseColors.success
                                  : Colors.white70,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _showSkeleton
                                  ? 'AI Skeleton ON'
                                  : 'AI Skeleton OFF',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: _showSkeleton
                                    ? PoiseColors.success
                                    : Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Bottom controls: opacity slider + shutter button.
          if (_permissionExplained && hasCameraReady)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.85),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.opacity_rounded,
                            size: 16,
                            color: Colors.white70,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Slider(
                              value: _overlayOpacity.clamp(0.10, 0.80),
                              min: 0.10,
                              max: 0.80,
                              activeColor: PoiseColors.purpleHi,
                              inactiveColor: Colors.white24,
                              onChanged: (v) =>
                                  setState(() => _overlayOpacity = v),
                            ),
                          ),
                          SizedBox(
                            width: 38,
                            child: Text(
                              '${(_overlayOpacity * 100).round()}%',
                              textAlign: TextAlign.end,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GestureDetector(
                        onTap: _isCapturing ? null : _captureShot,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: fullyLocked
                                  ? PoiseColors.success
                                  : Colors.white,
                              width: 4,
                            ),
                          ),
                          padding: const EdgeInsets.all(5),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isCapturing
                                  ? PoiseColors.inkMuted
                                  : fullyLocked
                                  ? PoiseColors.success
                                  : PoiseColors.purpleHi,
                            ),
                            child: _isCapturing
                                ? const Padding(
                                    padding: EdgeInsets.all(18),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.black,
                                    ),
                                  )
                                : fullyLocked
                                ? const Icon(
                                    Icons.check_rounded,
                                    color: Colors.black,
                                    size: 30,
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PermissionRationaleView extends StatelessWidget {
  const _PermissionRationaleView({
    required this.title,
    required this.onAllow,
    required this.onPickGallery,
    required this.onClose,
  });

  final String title;
  final VoidCallback onAllow;
  final VoidCallback onPickGallery;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _GlassIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Back',
                onPressed: onClose,
              ),
            ),
            const Spacer(),
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: PoiseColors.accent.withValues(alpha: 0.14),
                shape: BoxShape.circle,
                border: Border.all(
                  color: PoiseColors.accent.withValues(alpha: 0.4),
                ),
              ),
              child: const Icon(
                Icons.camera_alt_outlined,
                color: PoiseColors.accent,
                size: 32,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Camera access for live pose matching',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: PoiseColors.inkPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Poise overlays "$title" on your camera preview and runs on-device ML Kit pose detection to compare 8 joint angles in real time. No camera frames leave your phone.',
              style: const TextStyle(
                color: PoiseColors.inkSecondary,
                height: 1.45,
              ),
            ),
            const Spacer(),
            FilledButton.icon(
              onPressed: onAllow,
              style: FilledButton.styleFrom(
                backgroundColor: PoiseColors.accent,
                foregroundColor: PoiseColors.accentInk,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.videocam_outlined),
              label: const Text(
                'Enable Camera & Start',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onPickGallery,
              style: OutlinedButton.styleFrom(
                foregroundColor: PoiseColors.inkPrimary,
                side: const BorderSide(color: PoiseColors.border),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Pick Reference From Gallery'),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _CameraErrorView extends StatelessWidget {
  const _CameraErrorView({
    required this.message,
    required this.onRetry,
    required this.onPickGallery,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onPickGallery;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.no_photography_outlined,
              size: 46,
              color: PoiseColors.error,
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: PoiseColors.inkSecondary),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: onRetry,
              style: FilledButton.styleFrom(
                backgroundColor: PoiseColors.accent,
                foregroundColor: PoiseColors.accentInk,
              ),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry Camera'),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onPickGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Pick From Gallery'),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.45),
        foregroundColor: Colors.white,
        side: const BorderSide(color: Colors.white24),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}
