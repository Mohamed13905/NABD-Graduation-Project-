import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../physio/tracking/pose_source.dart';

/// Only the live picture, with an empty overlay: for the browser, where ML Kit cannot follow the body.
class PreviewCamera implements PoseSource {
  List<CameraDescription> _cameras = const [];
  int _index = 0;
  CameraController? _controller;

  @override
  TrackingEngine get engine => TrackingEngine.mediaPipePose;

  @override
  bool get isSample => false;

  @override
  bool get canSwitchCamera => _cameras.length > 1;

  @override
  Future<void> start(OnPose onPose) async {
    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
        if (_cameras.isEmpty) throw const ApiFailure(FailureKind.unexpected, code: 'camera.unavailable');
        // The front camera first, so the patient can see the screen.
        final front = _cameras.indexWhere((c) => c.lensDirection == CameraLensDirection.front);
        _index = front < 0 ? 0 : front;
      }
      final controller = _controller = CameraController(_cameras[_index], ResolutionPreset.medium, enableAudio: false);
      await controller.initialize();
    } on CameraException catch (e) {
      await stop();
      final isDenied = e.code.startsWith('CameraAccess') || e.code == 'NotAllowedError';
      throw ApiFailure(FailureKind.unexpected, code: isDenied ? 'camera.denied' : 'camera.unavailable');
    } on PlatformException {
      await stop();
      throw const ApiFailure(FailureKind.unexpected, code: 'camera.unavailable');
    }
  }

  @override
  Future<void> switchCamera() async {
    await stop();
    _index = (_index + 1) % _cameras.length;
    await start((_, _) {});
  }

  @override
  Future<void> stop() async {
    final controller = _controller;
    _controller = null;
    try {
      await controller?.dispose();
    } on Exception {
      // It never opened, or is gone already.
    }
  }

  @override
  Future<void> close() => stop();

  @override
  Widget preview(Widget overlay) => switch (_controller) {
    final controller? when controller.value.isInitialized => CameraPreview(controller, child: overlay),
    _ => const SizedBox.shrink(),
  };
}
