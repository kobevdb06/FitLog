import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show PlatformException, SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../camera/fit_camera.dart';
import '../photos/picked_copy.dart';
import '../theme/app_spacing.dart';
import 'messages.dart';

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
    // Dark whatever the theme: around a picture everything steps back.
    builder: (context) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: FitCameraView(
          title: title,
          hint: hint,
          frame: frame,
          front: front,
          gallery: gallery,
          confirmLabel: confirmLabel,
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
    this.confirmIcon,
    this.title,
    this.hint,
    this.frame = false,
    this.front = false,
    this.gallery = true,
  });

  /// The photo's path in the cache; from then on the caller's to delete.
  final Future<void> Function(String path) onConfirm;
  final String confirmLabel;
  final IconData? confirmIcon;

  /// What the photo is for, when this is a page of its own: the picture then
  /// fills the whole screen, with a cross to leave. Null inside another page.
  final String? title;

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
        showMessage(
          context,
          MessageKind.failed,
          'De foto lukte niet. Probeer opnieuw.',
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
    final page = widget.title != null;
    final picture = Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(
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
        // The buttons stand on the picture, on a shade that keeps them apart
        // from whatever is behind them.
        Align(
          alignment: Alignment.bottomCenter,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0xB3000000)],
              ),
            ),
            child: SafeArea(
              top: false,
              bottom: page,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xxl,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: shot != null || _confirming
                    ? _afterShot(context)
                    : _controls(context),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: SafeArea(
            bottom: false,
            top: page,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: _top(context),
            ),
          ),
        ),
      ],
    );
    if (page) return picture;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        child: picture,
      ),
    );
  }

  /// The cross, what the photo is for, and the lamp; under them what to aim
  /// at.
  Widget _top(BuildContext context) {
    final title = widget.title;
    final aiming = _shot == null && !_confirming && _ready;
    final lamp = aiming && (_camera?.hasTorch ?? false);
    final hint = aiming ? widget.hint : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null)
              _RoundButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: Icons.close,
                onPressed: () => Navigator.of(context).maybePop(),
              )
            else
              const SizedBox(width: _RoundButton.size),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: title == null && hint == null
                    ? null
                    : ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: _RoundButton.size,
                        ),
                        child: Center(
                          heightFactor: 1,
                          child: _Pill(title ?? hint!),
                        ),
                      ),
              ),
            ),
            if (lamp)
              _RoundButton(
                tooltip: _torch ? 'Lamp uit' : 'Lamp aan',
                icon: _torch ? Icons.flash_on : Icons.flash_off,
                onPressed: _toggleTorch,
              )
            else
              const SizedBox(width: _RoundButton.size),
          ],
        ),
        if (title != null && hint != null) ...[
          const SizedBox(height: AppSpacing.sm),
          _Pill(hint),
        ],
      ],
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
      ],
    );
  }

  Widget _problemView(BuildContext context, FitCameraProblem problem) {
    final alternative = widget.gallery
        ? ', of kies een foto uit je galerij.'
        : '.';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg,
          AppSpacing.xl,
          // Clear of the buttons at the bottom.
          120,
        ),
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
                  backgroundColor: Colors.white24,
                  foregroundColor: Colors.white,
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
    final canShoot = _ready && !_taking;
    return Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            // No taller than its button: it took the whole screen, and the
            // shutter stood halfway up the picture.
            heightFactor: 1,
            child: widget.gallery
                ? _RoundButton(
                    tooltip: 'Uit je galerij',
                    onPressed: _taking ? null : _fromGallery,
                    icon: Icons.photo_library_outlined,
                  )
                : null,
          ),
        ),
        Semantics(
          button: true,
          enabled: canShoot,
          label: 'Foto maken',
          child: GestureDetector(
            onTap: canShoot ? _take : null,
            child: Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
              padding: const EdgeInsets.all(5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: canShoot || _taking ? Colors.white : Colors.white38,
                ),
                child: _taking
                    ? const Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.black,
                        ),
                      )
                    : null,
              ),
            ),
          ),
        ),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            heightFactor: 1,
            child: _camera?.canSwitch ?? false
                ? _RoundButton(
                    tooltip: _front ? 'Camera achteraan' : 'Camera vooraan',
                    onPressed: _ready ? _switch : null,
                    icon: Icons.cameraswitch_outlined,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  /// The main button in white, on both themes: it stands on the picture.
  Widget _afterShot(BuildContext context) {
    final icon = widget.confirmIcon;
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppSpacing.mainButton),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              backgroundColor: const Color(0xCC10141C),
              foregroundColor: Colors.white,
            ),
            onPressed: _confirming ? null : _again,
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Text('Opnieuw'),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          flex: 4,
          child: FilledButton(
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              backgroundColor: const Color(0xFFF1F3F7),
              foregroundColor: const Color(0xFF10141C),
              disabledBackgroundColor: Colors.white38,
              disabledForegroundColor: const Color(0xFF10141C),
            ),
            onPressed: _confirming ? null : _confirm,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Text(widget.confirmLabel),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A round button that stands on the picture.
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  static const double size = 52;

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(size),
      backgroundColor: const Color(0x99000000),
      foregroundColor: Colors.white,
      disabledBackgroundColor: const Color(0x99000000),
      disabledForegroundColor: Colors.white54,
    ),
    onPressed: onPressed,
    icon: Icon(icon, size: 24),
  );
}

/// A few words that stand on the picture.
class _Pill extends StatelessWidget {
  const _Pill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0x99000000),
      borderRadius: BorderRadius.circular(AppSpacing.xl),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: Colors.white),
      ),
    ),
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
