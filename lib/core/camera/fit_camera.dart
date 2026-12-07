import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Why the camera could not open.
enum FitCameraProblem {
  /// You said no, now or before.
  denied,

  /// No camera on this device.
  missing,

  /// Anything else.
  failed,
}

class FitCameraException implements Exception {
  const FitCameraException(this.problem);

  final FitCameraProblem problem;
}

/// FitLog's own camera (DECISIONS 340-341): the real one on a phone, a fake
/// in the tests.
abstract interface class FitCamera {
  /// Opens the camera at the back, or the one at the front with [front];
  /// throws [FitCameraException].
  Future<void> open({bool front = false});

  /// Width over height of the preview, held upright.
  double get aspectRatio;

  Widget preview();

  /// Whether there is a light to switch on.
  bool get hasTorch;

  Future<void> setTorch(bool on);

  /// Whether there is a camera on the other side too.
  bool get canSwitch;

  /// Takes a photo; its file in the cache is the caller's to delete.
  Future<String> takePicture();

  Future<void> close();
}

/// Makes the camera; overridden in the tests.
final fitCameraProvider = Provider<FitCamera Function()>(
  (ref) => CameraXFitCamera.new,
);

/// The plugin's camera (CameraX on Android), without sound.
class CameraXFitCamera implements FitCamera {
  CameraController? _controller;
  bool _torch = false;
  bool _canSwitch = false;
  bool _front = false;

  @override
  Future<void> open({bool front = false}) async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      throw FitCameraException(_problem(e));
    }
    if (cameras.isEmpty) {
      throw const FitCameraException(FitCameraProblem.missing);
    }
    final wanted = front ? CameraLensDirection.front : CameraLensDirection.back;
    final chosen = cameras.firstWhere(
      (c) => c.lensDirection == wanted,
      orElse: () => cameras.first,
    );
    _canSwitch =
        cameras.any((c) => c.lensDirection == CameraLensDirection.front) &&
        cameras.any((c) => c.lensDirection == CameraLensDirection.back);
    _front = chosen.lensDirection == CameraLensDirection.front;
    final controller = CameraController(
      chosen,
      ResolutionPreset.high,
      // No microphone: a photo needs none.
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.jpeg,
    );
    try {
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
    } on CameraException catch (e) {
      await controller.dispose();
      throw FitCameraException(_problem(e));
    }
    _controller = controller;
  }

  static FitCameraProblem _problem(CameraException e) => switch (e.code) {
    'CameraAccessDenied' ||
    'CameraAccessDeniedWithoutPrompt' ||
    'CameraAccessRestricted' => FitCameraProblem.denied,
    'cameraNotFound' || 'noCamerasAvailable' => FitCameraProblem.missing,
    _ => FitCameraProblem.failed,
  };

  @override
  double get aspectRatio {
    final ratio = _controller?.value.aspectRatio ?? 4 / 3;
    // The plugin gives it lying down.
    return ratio > 1 ? 1 / ratio : ratio;
  }

  @override
  Widget preview() => _controller?.buildPreview() ?? const SizedBox.shrink();

  /// The front camera of most phones has no light.
  @override
  bool get hasTorch => _controller != null && !_front;

  @override
  bool get canSwitch => _canSwitch;

  @override
  Future<void> setTorch(bool on) async {
    final controller = _controller;
    if (controller == null || on == _torch) return;
    try {
      await controller.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      _torch = on;
    } on CameraException {
      // No light on this camera: the button simply does nothing.
    }
  }

  @override
  Future<String> takePicture() async {
    final controller = _controller;
    if (controller == null) {
      throw const FitCameraException(FitCameraProblem.failed);
    }
    try {
      return (await controller.takePicture()).path;
    } on CameraException {
      throw const FitCameraException(FitCameraProblem.failed);
    }
  }

  @override
  Future<void> close() async {
    final controller = _controller;
    _controller = null;
    _torch = false;
    await controller?.dispose();
  }
}
