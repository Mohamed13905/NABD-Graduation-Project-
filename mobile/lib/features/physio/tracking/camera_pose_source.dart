import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/physio_dtos.dart';
import '../../../core/error/api_failure.dart';
import 'pose.dart';
import 'pose_source.dart';

class CameraPoseSources implements PoseSources {
  const CameraPoseSources();

  static bool get isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  bool get isAvailable => isSupported;

  @override
  PoseSource open(ExerciseDto exercise) => CameraPoseSource();
}

/// The phone's camera and Google ML Kit, whose pose model is the one behind MediaPipe Pose (BlazePose).
/// Everything runs on the phone. No picture is saved or sent.
class CameraPoseSource implements PoseSource {
  final _detector = PoseDetector(options: PoseDetectorOptions());
  final _clock = Stopwatch()..start();
  List<CameraDescription> _cameras = const [];
  CameraDescription? _camera;
  CameraController? _controller;
  OnPose? _onPose;
  bool _isBusy = false;

  @override
  TrackingEngine get engine => TrackingEngine.mediaPipePose;

  @override
  bool get isSample => false;

  @override
  bool get canSwitchCamera => _cameras.map((c) => c.lensDirection).toSet().length > 1;

  @override
  Future<void> start(OnPose onPose) async {
    _onPose = onPose;
    try {
      _cameras = [...(await availableCameras()).where((c) => c.lensDirection != CameraLensDirection.external)];
      if (_cameras.isEmpty) throw const ApiFailure(FailureKind.unexpected, code: 'camera.unavailable');
      // The front camera first, so the patient can see the screen.
      _camera ??= _cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.front, orElse: () => _cameras.first);
      // The pictures are read as upright, and the phone stands far away for minutes without a touch.
      await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      await WakelockPlus.enable();
      final controller = _controller = CameraController(
        _camera!,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid ? ImageFormatGroup.nv21 : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await controller.startImageStream((image) => _read(image, controller));
    } on CameraException catch (e) {
      await stop();
      throw ApiFailure(FailureKind.unexpected, code: e.code.startsWith('CameraAccess') ? 'camera.denied' : 'camera.unavailable');
    } on PlatformException {
      await stop();
      throw const ApiFailure(FailureKind.unexpected, code: 'camera.unavailable');
    }
  }

  @override
  Future<void> switchCamera() async {
    final onPose = _onPose;
    if (onPose == null || !canSwitchCamera) return;
    final next = _cameras.firstWhere((c) => c.lensDirection != _camera!.lensDirection);
    await stop();
    _camera = next;
    await start(onPose);
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    try {
      await WakelockPlus.disable();
      await SystemChrome.setPreferredOrientations([]);
      await controller?.dispose();
    } on Exception {
      // It never opened, or is gone already.
    }
  }

  @override
  Future<void> close() async {
    await stop();
    try {
      await _detector.close();
    } on PlatformException {
      // Nothing was open.
    }
  }

  @override
  Widget preview(Widget overlay) => switch (_controller) {
    final controller? when controller.value.isInitialized => CameraPreview(controller, child: overlay),
    _ => const SizedBox.shrink(),
  };

  /// Reads one picture at a time and skips the ones in between, so slow phones stay in step with the movement.
  Future<void> _read(CameraImage image, CameraController controller) async {
    if (_isBusy || controller != _controller) return;
    _isBusy = true;
    final at = _clock.elapsed;
    try {
      final camera = controller.description;
      final size = Size(image.width.toDouble(), image.height.toDouble());
      final poses = await _detector.processImage(
        InputImage.fromBytes(
          bytes: image.planes.first.bytes,
          metadata: InputImageMetadata(
            size: size,
            rotation: InputImageRotationValue.fromRawValue(camera.sensorOrientation) ?? InputImageRotation.rotation0deg,
            format: Platform.isAndroid ? InputImageFormat.nv21 : InputImageFormat.bgra8888,
            bytesPerRow: image.planes.first.bytesPerRow,
          ),
        ),
      );
      if (controller != _controller) return;
      final landmarks = poses.firstOrNull?.landmarks ?? const {};
      _onPose?.call(
        PoseFrame.fromCamera(
          {
            for (final point in BodyPoint.values)
              if (landmarks[PoseLandmarkType.values.byName(point.name)] case final l?) point: PosePoint(Offset(l.x, l.y), l.likelihood),
          },
          imageSize: size,
          rotation: camera.sensorOrientation,
          isFront: camera.lensDirection == CameraLensDirection.front,
          isIOS: Platform.isIOS,
        ),
        at,
      );
    } on PlatformException {
      // One unreadable picture. The next one follows at once.
    } finally {
      _isBusy = false;
    }
  }
}
