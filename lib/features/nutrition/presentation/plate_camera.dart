import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/dialogs.dart';
import 'photo_estimate_screen.dart' show pickPlate, preparePhoto;

/// Why the camera could not open.
enum PlateCameraProblem {
  /// You said no, now or before.
  denied,

  /// No camera on this device, or none at the back.
  missing,

  /// Anything else.
  failed,
}

class PlateCameraException implements Exception {
  const PlateCameraException(this.problem);

  final PlateCameraProblem problem;
}

/// The camera under FitLog's own view: the real one on a phone, a fake in
/// the tests (DECISIONS 340).
abstract interface class PlateCamera {
  /// Opens the camera at the back; throws [PlateCameraException].
  Future<void> open();

  /// Width over height of the preview, held upright.
  double get aspectRatio;

  Widget preview();

  /// Whether there is a light to switch on.
  bool get hasTorch;

  Future<void> setTorch(bool on);

  /// A photo, scaled down and without its metadata; the camera's own file
  /// is gone by then.
  Future<Uint8List> capture();

  Future<void> close();
}

/// Makes the camera; overridden in the tests.
final plateCameraProvider = Provider<PlateCamera Function()>(
  (ref) => CameraXPlateCamera.new,
);

/// The plugin's camera (CameraX on Android), without sound.
class CameraXPlateCamera implements PlateCamera {
  CameraController? _controller;
  bool _torch = false;

  @override
  Future<void> open() async {
    final List<CameraDescription> cameras;
    try {
      cameras = await availableCameras();
    } on CameraException catch (e) {
      throw PlateCameraException(_problem(e));
    }
    if (cameras.isEmpty) {
      throw const PlateCameraException(PlateCameraProblem.missing);
    }
    final back = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      back,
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
      throw PlateCameraException(_problem(e));
    }
    _controller = controller;
  }

  static PlateCameraProblem _problem(CameraException e) => switch (e.code) {
    'CameraAccessDenied' ||
    'CameraAccessDeniedWithoutPrompt' ||
    'CameraAccessRestricted' => PlateCameraProblem.denied,
    'cameraNotFound' || 'noCamerasAvailable' => PlateCameraProblem.missing,
    _ => PlateCameraProblem.failed,
  };

  @override
  double get aspectRatio {
    final ratio = _controller?.value.aspectRatio ?? 4 / 3;
    // The plugin gives it lying down.
    return ratio > 1 ? 1 / ratio : ratio;
  }

  @override
  Widget preview() => _controller?.buildPreview() ?? const SizedBox.shrink();

  @override
  bool get hasTorch => _controller != null;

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
  Future<Uint8List> capture() async {
    final controller = _controller;
    if (controller == null) {
      throw const PlateCameraException(PlateCameraProblem.failed);
    }
    final XFile shot;
    try {
      shot = await controller.takePicture();
    } on CameraException {
      throw const PlateCameraException(PlateCameraProblem.failed);
    }
    return preparePhoto(shot.path);
  }

  @override
  Future<void> close() async {
    final controller = _controller;
    _controller = null;
    _torch = false;
    await controller?.dispose();
  }
}

/// FitLog's own camera for a plate (DECISIONS 340): open as soon as the
/// AI-scan tab is, a frame to aim with, and after the shot only *Scan*.
/// Nothing leaves the phone before that tap.
class PlateCameraView extends ConsumerStatefulWidget {
  const PlateCameraView({super.key, required this.onScan});

  /// The photo, when *Scan* is tapped.
  final void Function(Uint8List photo) onScan;

  @override
  ConsumerState<PlateCameraView> createState() => _PlateCameraViewState();
}

class _PlateCameraViewState extends ConsumerState<PlateCameraView>
    with WidgetsBindingObserver {
  PlateCamera? _camera;
  bool _ready = false;
  bool _opening = false;
  bool _taking = false;
  bool _torch = false;
  PlateCameraProblem? _problem;

  /// The shot, waiting for *Scan* or *Opnieuw*.
  Uint8List? _shot;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Out of sight the camera is let go, as Android asks; back, it opens
    // again - unless a shot is waiting.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_close());
      if (mounted) setState(() => _ready = false);
    } else if (state == AppLifecycleState.resumed && _shot == null) {
      _open();
    }
  }

  Future<void> _open() async {
    if (_opening || _camera != null) return;
    _opening = true;
    setState(() => _problem = null);
    final camera = ref.read(plateCameraProvider)();
    try {
      await camera.open();
      if (!mounted) {
        await camera.close();
        return;
      }
      setState(() {
        _camera = camera;
        _ready = true;
        _torch = false;
      });
    } on PlateCameraException catch (e) {
      if (mounted) setState(() => _problem = e.problem);
    } on Object {
      if (mounted) setState(() => _problem = PlateCameraProblem.failed);
    } finally {
      _opening = false;
    }
  }

  Future<void> _close() async {
    final camera = _camera;
    _camera = null;
    await camera?.close();
  }

  Future<void> _take() async {
    final camera = _camera;
    if (camera == null || _taking) return;
    setState(() => _taking = true);
    try {
      final photo = await camera.capture();
      if (!mounted) return;
      setState(() => _shot = photo);
      // The shot is what is looked at now: the camera can rest.
      await _close();
      if (mounted) setState(() => _ready = false);
    } on Object {
      if (mounted) {
        showSnack(
          context,
          'De foto lukte niet. Probeer opnieuw.',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  Future<void> _fromGallery() async {
    await _close();
    if (mounted) setState(() => _ready = false);
    if (!mounted) return;
    final photo = await pickPlate(context, from: ImageSource.gallery);
    if (!mounted) return;
    if (photo != null) {
      setState(() => _shot = photo);
      // Coming back from the gallery may have opened it again meanwhile.
      await _close();
      if (mounted) setState(() => _ready = false);
    } else {
      _open();
    }
  }

  void _again() {
    setState(() => _shot = null);
    _open();
  }

  Future<void> _toggleTorch() async {
    final camera = _camera;
    if (camera == null) return;
    await camera.setTorch(!_torch);
    if (mounted) setState(() => _torch = !_torch);
  }

  @override
  Widget build(BuildContext context) {
    final shot = _shot;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              child: ColoredBox(
                color: Colors.black,
                child: shot != null
                    ? Image.memory(
                        shot,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      )
                    : _viewfinder(context),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (shot != null) _afterShot(context, shot) else _controls(context),
        ],
      ),
    );
  }

  Widget _viewfinder(BuildContext context) {
    final camera = _camera;
    if (_problem case final problem?) return _problemView(context, problem);
    if (!_ready || camera == null) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        // The preview fills the frame; what sticks out is cut off.
        FittedBox(
          fit: BoxFit.cover,
          clipBehavior: Clip.hardEdge,
          child: SizedBox(
            width: 1000 * camera.aspectRatio,
            height: 1000,
            child: camera.preview(),
          ),
        ),
        const IgnorePointer(child: CustomPaint(painter: _FramePainter())),
        Positioned(
          left: AppSpacing.md,
          right: AppSpacing.md,
          top: AppSpacing.md,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  'Zet je bord in het kader',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _problemView(BuildContext context, PlateCameraProblem problem) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white,
                size: 48,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                switch (problem) {
                  PlateCameraProblem.denied =>
                    'FitLog mag de camera niet gebruiken. Geef toestemming in '
                        'de instellingen van je toestel, of kies een foto uit '
                        'je galerij.',
                  PlateCameraProblem.missing =>
                    'Dit toestel heeft geen camera. Kies een foto uit je '
                        'galerij.',
                  PlateCameraProblem.failed =>
                    'De camera ging niet open. Probeer opnieuw, of kies een '
                        'foto uit je galerij.',
                },
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              if (problem != PlateCameraProblem.missing) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white70),
                  ),
                  onPressed: _open,
                  child: const Text('Opnieuw proberen'),
                ),
              ],
            ],
          ),
        ),
      );

  Widget _controls(BuildContext context) {
    final theme = Theme.of(context);
    final canShoot = _ready && !_taking;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: IconButton.filledTonal(
              tooltip: 'Uit je galerij',
              onPressed: _taking ? null : _fromGallery,
              icon: const Icon(Icons.photo_library_outlined),
            ),
          ),
        ),
        Semantics(
          button: true,
          label: 'Foto maken',
          child: GestureDetector(
            onTap: canShoot ? _take : null,
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: theme.colorScheme.onSurface,
                  width: 4,
                ),
              ),
              padding: const EdgeInsets.all(5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: canShoot
                      ? AppColors.accentOf(context)
                      : theme.colorScheme.surfaceContainerHighest,
                ),
                child: _taking
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 30,
                      ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: IconButton.filledTonal(
              tooltip: _torch ? 'Lamp uit' : 'Lamp aan',
              onPressed: _ready && (_camera?.hasTorch ?? false)
                  ? _toggleTorch
                  : null,
              icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
            ),
          ),
        ),
      ],
    );
  }

  Widget _afterShot(BuildContext context, Uint8List shot) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: _again,
          icon: const Icon(Icons.refresh),
          label: const Text('Opnieuw'),
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        flex: 2,
        child: FilledButton.icon(
          onPressed: () => widget.onScan(shot),
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text('Scan'),
        ),
      ),
    ],
  );
}

/// Four corners to aim the plate with, in white.
class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = (size.shortestSide * 0.78).clamp(0.0, size.shortestSide);
    final rect = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: side,
      height: side,
    );
    final arm = side * 0.14;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (corner, dx, dy) in [
      (rect.topLeft, 1.0, 1.0),
      (rect.topRight, -1.0, 1.0),
      (rect.bottomLeft, 1.0, -1.0),
      (rect.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(corner, corner + Offset(arm * dx, 0), paint);
      canvas.drawLine(corner, corner + Offset(0, arm * dy), paint);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) => false;
}
