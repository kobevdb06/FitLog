import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/calc/nutrition.dart';
import '../../../core/theme/app_spacing.dart';
import '../../share/domain/scanned_qr.dart';

/// The camera, pointed at the barcode on a package. It reads on the phone
/// (the model is in the app, and ML Kit's logging is cut off in the
/// manifest, DECISIONS 266) and hands back one normalized barcode; what is
/// done with it is up to whoever opened it.
class BarcodeScanScreen extends StatefulWidget {
  const BarcodeScanScreen({super.key});

  /// The barcode, as `normalizeBarcode` makes it, or null if you backed out.
  static Future<String?> open(BuildContext context) => Navigator.of(context)
      .push<String>(
        MaterialPageRoute<String>(
          builder: (context) => const BarcodeScanScreen(),
        ),
      );

  @override
  State<BarcodeScanScreen> createState() => _BarcodeScanScreenState();
}

class _BarcodeScanScreenState extends State<BarcodeScanScreen> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  /// Set the moment a code is accepted: the frames that keep coming while
  /// the screen closes are not a second scan.
  bool _handled = false;
  bool _misread = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      final code = normalizeBarcode(
        raw,
        upcE: barcode.format == BarcodeFormat.upcE,
      );
      if (code == null) {
        if (!_misread && mounted) setState(() => _misread = true);
        continue;
      }
      _handled = true;
      Navigator.of(context).pop(code);
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Barcode scannen'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flashlight_on_outlined),
            tooltip: 'Zaklamp',
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Text(
                  'De camera is niet beschikbaar: ${error.errorCode.name}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Text(
                  _misread
                      ? 'Die barcode las niet goed. Houd hem recht en dichterbij.'
                      : 'Richt op de barcode op de verpakking.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _misread ? Colors.amber : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The camera inside a screen, with a frame in the middle to hold the
/// barcode or QR in: the Barcode tab of Log voeding (DECISIONS 328).
/// While [paused], frames are ignored.
class BarcodeScanView extends StatefulWidget {
  const BarcodeScanView({
    super.key,
    required this.onCode,
    required this.onProduct,
    this.paused = false,
  });

  final ValueChanged<String> onCode;
  final ValueChanged<ScannedProduct> onProduct;
  final bool paused;

  @override
  State<BarcodeScanView> createState() => _BarcodeScanViewState();
}

class _BarcodeScanViewState extends State<BarcodeScanView> {
  final _controller = MobileScannerController(
    formats: const [
      BarcodeFormat.qrCode,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  String? _message;
  String? _last;

  @override
  void didUpdateWidget(BarcodeScanView old) {
    super.didUpdateWidget(old);
    // Done with the last code: the same one may be scanned again.
    if (old.paused && !widget.paused) _last = null;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (widget.paused) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw == null || raw.isEmpty) continue;
      if (barcode.format == BarcodeFormat.qrCode) {
        switch (decodeScannedQr(raw)) {
          case final ScannedProduct product:
            if (raw == _last) continue;
            _last = raw;
            _show(null);
            widget.onProduct(product);
            return;
          case ScannedRoutine():
            _show('Dit is een routine. Gebruik Routine scannen.');
          case UnknownQr(:final message):
            _show(message);
        }
        continue;
      }
      final code = normalizeBarcode(
        raw,
        upcE: barcode.format == BarcodeFormat.upcE,
      );
      if (code == null) {
        _show('Die barcode las niet goed. Houd hem recht en dichterbij.');
        continue;
      }
      // The same code held in view is one scan, not one per frame.
      if (code == _last) return;
      _last = code;
      _show(null);
      widget.onCode(code);
      return;
    }
  }

  void _show(String? message) {
    if (mounted && _message != message) setState(() => _message = message);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _controller,
              onDetect: _onDetect,
              // Only what is inside the frame: the same rectangle as drawn.
              scanWindow: Rect.fromCenter(
                center: box.biggest.center(Offset.zero),
                width: box.maxWidth * 0.85,
                height: box.maxHeight * 0.65,
              ),
              errorBuilder: (context, error) => ColoredBox(
                color: theme.colorScheme.surfaceContainerHighest,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Text(
                      'De camera is niet beschikbaar: ${error.errorCode.name}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
            // The frame: the barcode or QR code goes in here.
            Center(
              child: FractionallySizedBox(
                widthFactor: 0.85,
                heightFactor: 0.65,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  ),
                ),
              ),
            ),
            Positioned(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
              child: Text(
                _message ?? 'Scan de barcode of QR-code binnen het kader',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: _message == null ? Colors.white : Colors.amber,
                  shadows: const [Shadow(blurRadius: 4)],
                ),
              ),
            ),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: IconButton.filledTonal(
                icon: const Icon(Icons.flashlight_on_outlined),
                tooltip: 'Zaklamp',
                onPressed: () => _controller.toggleTorch(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
