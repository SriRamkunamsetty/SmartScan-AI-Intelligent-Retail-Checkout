import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'glass.dart';

/// Camera barcode scan backup sheet powered by `mobile_scanner`.
class CameraScannerSheet extends StatefulWidget {
  const CameraScannerSheet({super.key, required this.onBarcodeDetected});

  final ValueChanged<String> onBarcodeDetected;

  @override
  State<CameraScannerSheet> createState() => _CameraScannerSheetState();
}

class _CameraScannerSheetState extends State<CameraScannerSheet> {
  final _ctrl = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code128,
      BarcodeFormat.qrCode,
    ],
  );
  bool _handled = false;
  bool _torchOn = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final raw = capture.barcodes.firstOrNull?.rawValue?.trim();
    if (raw == null || raw.isEmpty) return;
    _handled = true;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
    widget.onBarcodeDetected(raw);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.72,
      decoration: BoxDecoration(
        color: C.ink,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _ctrl,
            onDetect: _onDetect,
            errorBuilder: (ctx, err) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CupertinoIcons.camera_fill, size: 42, color: p.rose),
                    const SizedBox(height: 12),
                    const Text(
                      'Camera unavailable',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Allow Camera permission in Settings or use your Bluetooth HID barcode scanner.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Minimalist corner viewfinder frame matching the SmartScan AI brand logo.
          Center(
            child: SizedBox(
              width: 240,
              height: 170,
              child: CustomPaint(painter: _ViewfinderPainter()),
            ),
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Row(
              children: [
                Glass(
                  radius: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  useBlur: true,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(CupertinoIcons.barcode_viewfinder, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Camera Backup Scan',
                        style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.55)),
                  tooltip: 'Toggle flash',
                  onPressed: () {
                    setState(() => _torchOn = !_torchOn);
                    _ctrl.toggleTorch();
                  },
                  icon: Icon(
                    _torchOn ? CupertinoIcons.bolt_fill : CupertinoIcons.bolt_slash,
                    color: _torchOn ? C.mint : Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black.withValues(alpha: 0.55)),
                  tooltip: 'Close scanner',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(CupertinoIcons.xmark, color: Colors.white, size: 18),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: 28,
            left: 24,
            right: 24,
            child: Glass(
              radius: 20,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              useBlur: true,
              child: const Text(
                'Align the product barcode inside the frame. It adds automatically.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    const len = 30.0;
    const r = 14.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      ..moveTo(0, h - len)
      ..lineTo(0, h - r)
      ..quadraticBezierTo(0, h, r, h)
      ..lineTo(len, h)
      ..moveTo(w - len, h)
      ..lineTo(w - r, h)
      ..quadraticBezierTo(w, h, w, h - r)
      ..lineTo(w, h - len);

    canvas.drawPath(path, paint);

    // Subtle horizontal scan guide line
    final beam = Paint()
      ..color = C.mint.withValues(alpha: 0.85)
      ..strokeWidth = 2.0;
    canvas.drawLine(Offset(14, h / 2), Offset(w - 14, h / 2), beam);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
