import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../camera/fit_camera.dart';
import '../photos/picked_copy.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'dialogs.dart';

/// Opens FitLog's own camera as a page of its own (DECISIONS 341): a photo,
/// then *Opnieuw* or [confirmLabel]. Gives back the path of the photo in the
/// cache, which is the caller's to read and delete; null when you backed
/// out.
Future<String?> takeFitPhoto(
  BuildContext context, {
  required String title,
  String? hint,
  bool frame = false,
  bool front = false,
  bool gallery = true,
  String confirmLabel = 'Gebruiken',
}) => Navigator.of(context, rootNavigator: true).push<String>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (context) => Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        top: false,
        child: FitCameraView(
          hint: hint,
          frame: frame,
          front: front,
          gallery: gallery,
          confirmLabel: confirmLabel,
          confirmIcon: Icons.check,
          onConfirm: (path) async => Navigator.of(context).pop(path),
        ),
      ),
    ),
  ),
);

/// FitLog's own camera (DECISIONS 340-341): open at once, a frame to aim
/// with if asked, and after the shot only *Opnieuw* or [confirmLabel]. The
/// photo stays on the phone until [onConfirm] takes it.
class FitCameraView extends ConsumerStatefulWidget {
  const FitCameraView({
    super.key,
    required this.onConfirm,
    required this.confirmLabel,
    this.confirmIcon = Icons.check,
    this.hint,
    this.frame = false,
    this.front = false,
    this.gallery = true,
  });

  /// The photo's path in the cache; from then on the caller's to delete.
  final Future<void> Function(String path) onConfirm;
  final String confirmLabel;
  final IconData confirmIcon;

  /// A line at the top of the picture: "Zet je bord in het kader".
  final String? hint;

  /// Four corners to aim with.
  final bool frame;

  /// Starts with the camera at the front.
  final bool front;

  /// A button for a photo from the gallery instead.
  final bool gallery;

  @override
  ConsumerState<FitCameraView> createState() => _FitCameraViewState();
}

class _FitCameraViewState extends ConsumerState<FitCameraView>
    with WidgetsBindingObserver {
  FitCamera? _camera;
  bool _ready = false;
  bool _opening = false;
  bool _taking = false;
  bool _confirming = false;
  bool _torch = false;
  late bool _front = widget.front;
  FitCameraProblem? _problem;

  /// The shot, waiting for *Opnieuw* or the confirm button.
  String? _shot;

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
    // A shot nobody took is not kept.
    if (_shot case final shot?) unawaited(forgetPickedCopy(shot));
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
    final camera = ref.read(fitCameraProvider)();
    try {
      await camera.open(front: _front);
      if (!mounted || _shot != null) {
        await camera.close();
        return;
      }
      setState(() {
        _camera = camera;
        _ready = true;
        _torch = false;
      });
    } on FitCameraException catch (e) {
      if (mounted) setState(() => _problem = e.problem);
    } on Object {
      if (mounted) setState(() => _problem = FitCameraProblem.failed);
    } finally {
      _opening = false;
    }
  }

  Future<void> _close() async {
    final camera = _camera;
    _camera = null;
    await camera?.close();
  }

  /// The camera rests while a shot is looked at.
  Future<void> _rest() async {
    await _close();
    if (mounted) setState(() => _ready = false);
  }

  Future<void> _take() async {
    final camera = _camera;
    if (camera == null || _taking) return;
    setState(() => _taking = true);
    try {
      final path = await camera.takePicture();
      if (!mounted) {
        await forgetPickedCopy(path);
        return;
      }
      setState(() => _shot = path);
      await _rest();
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
    await _rest();
    XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    } on PlatformException {
      picked = null;
    }
    if (!mounted) {
      if (picked != null) await forgetPickedCopy(picked.path);
      return;
    }
    if (picked != null) {
      setState(() => _shot = picked!.path);
      // Coming back from the gallery may have opened it again meanwhile.
      await _rest();
    } else {
      _open();
    }
  }

  void _again() {
    final shot = _shot;
    setState(() => _shot = null);
    // The camera first; the old shot goes meanwhile.
    _open();
    if (shot != null) unawaited(forgetPickedCopy(shot));
  }

  Future<void> _confirm() async {
    final shot = _shot;
    if (shot == null || _confirming) return;
    setState(() => _confirming = true);
    try {
      // From here the photo is the caller's.
      _shot = null;
      await widget.onConfirm(shot);
    } finally {
      if (mounted) {
        setState(() => _confirming = false);
        // Back on this screen (a page on top closed again): ready for
        // another. Not on a page that is going away.
        final current = ModalRoute.of(context)?.isCurrent ?? true;
        if (current && _shot == null && _camera == null) _open();
      }
    }
  }

  Future<void> _toggleTorch() async {
    final camera = _camera;
    if (camera == null) return;
    await camera.setTorch(!_torch);
    if (mounted) setState(() => _torch = !_torch);
  }

  Future<void> _switch() async {
    _front = !_front;
    await _rest();
    _open();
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
                    ? Image.file(
                        File(shot),
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (context, _, _) => const Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : _confirming
                    ? const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      )
                    : _viewfinder(context),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (shot != null || _confirming)
            _afterShot(context)
          else
            _controls(context),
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
        if (widget.frame)
          const IgnorePointer(child: CustomPaint(painter: _FramePainter())),
        if (widget.hint case final hint?)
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  child: Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _problemView(BuildContext context, FitCameraProblem problem) {
    final alternative = widget.gallery
        ? ', of kies een foto uit je galerij.'
        : '.';
    return Center(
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
                FitCameraProblem.denied =>
                  'FitLog mag de camera niet gebruiken. Geef toestemming in '
                      'de instellingen van je toestel$alternative',
                FitCameraProblem.missing =>
                  'Dit toestel heeft geen camera'
                      '${widget.gallery ? '. Kies een foto uit je galerij.' : '.'}',
                FitCameraProblem.failed =>
                  'De camera ging niet open. Probeer opnieuw$alternative',
              },
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white),
            ),
            if (problem != FitCameraProblem.missing) ...[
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
  }

  Widget _controls(BuildContext context) {
    final theme = Theme.of(context);
    final canShoot = _ready && !_taking;
    final camera = _camera;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: widget.gallery
                ? IconButton.filledTonal(
                    tooltip: 'Uit je galerij',
                    onPressed: _taking ? null : _fromGallery,
                    icon: const Icon(Icons.photo_library_outlined),
                  )
                : null,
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
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (camera?.canSwitch ?? false)
                IconButton.filledTonal(
                  tooltip: _front ? 'Camera achteraan' : 'Camera vooraan',
                  onPressed: _ready ? _switch : null,
                  icon: const Icon(Icons.cameraswitch_outlined),
                ),
              if (camera?.hasTorch ?? false) ...[
                const SizedBox(width: AppSpacing.xs),
                IconButton.filledTonal(
                  tooltip: _torch ? 'Lamp uit' : 'Lamp aan',
                  onPressed: _ready ? _toggleTorch : null,
                  icon: Icon(_torch ? Icons.flash_on : Icons.flash_off),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _afterShot(BuildContext context) => Row(
    children: [
      Expanded(
        child: OutlinedButton.icon(
          onPressed: _confirming ? null : _again,
          icon: const Icon(Icons.refresh),
          label: const Text('Opnieuw'),
        ),
      ),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        flex: 2,
        child: FilledButton.icon(
          onPressed: _confirming ? null : _confirm,
          icon: Icon(widget.confirmIcon),
          label: Text(widget.confirmLabel),
        ),
      ),
    ],
  );
}

/// Four corners to aim with, in white.
class _FramePainter extends CustomPainter {
  const _FramePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide * 0.78;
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
