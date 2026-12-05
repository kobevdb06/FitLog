import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/calc/nutrition.dart';
import '../../../core/theme/app_spacing.dart';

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
