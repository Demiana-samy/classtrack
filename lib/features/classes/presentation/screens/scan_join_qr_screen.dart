import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';

/// What the scanner returns to the Join Class screen.
class QrScanResult {
  const QrScanResult({required this.rawValue, required this.latency});

  final String rawValue;

  /// Time from "camera ready" to "QR decoded" (on-device ML Kit). Reported in R4.
  final Duration latency;
}

/// AI feature (assignment P6): scan the class join QR code ON THE DEVICE.
///
/// `mobile_scanner` runs Google ML Kit Barcode Scanning on Android (bundled
/// model, works offline) and Apple Vision on iOS. No image ever leaves the
/// phone; only the 6-character code is sent to the `joinClass` function.
class ScanJoinQrScreen extends StatefulWidget {
  const ScanJoinQrScreen({super.key});

  @override
  State<ScanJoinQrScreen> createState() => _ScanJoinQrScreenState();
}

class _ScanJoinQrScreenState extends State<ScanJoinQrScreen> with SingleTickerProviderStateMixin {
  final _scanner = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  final _stopwatch = Stopwatch();
  bool _done = false;
  String? _hint;

  /// Explicit animation: the green line that sweeps over the frame.
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);
  late final Animation<double> _line = Tween<double>(begin: 0.05, end: 0.95)
      .animate(CurvedAnimation(parent: _sweep, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _scanner.start();
      _stopwatch.start(); // camera is ready: latency counts from here
    } catch (_) {
      if (mounted) setState(() => _hint = 'Camera is not available. Type the code instead.');
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      if (JoinCode.fromQrPayload(raw) == null) {
        setState(() => _hint = 'This QR code is not a ClassTrack class code.');
        continue;
      }
      _done = true;
      _stopwatch.stop();
      final latency = _stopwatch.elapsed;
      debugPrint('[AI] QR decoded on-device in ${latency.inMilliseconds} ms');
      unawaited(_scanner.stop());
      Navigator.of(context).pop(QrScanResult(rawValue: raw, latency: latency));
      return;
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    unawaited(_scanner.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan class QR'),
        actions: [
          IconButton(
            tooltip: 'Flash',
            icon: const Icon(Icons.flash_on),
            onPressed: () => _scanner.toggleTorch(),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, box) {
          final side = (box.maxWidth * 0.7).clamp(180.0, 320.0);
          final window = Rect.fromCenter(
            center: Offset(box.maxWidth / 2, box.maxHeight / 2 - 40),
            width: side,
            height: side,
          );
          return Stack(
            children: [
              Positioned.fill(
                child: MobileScanner(
                  controller: _scanner,
                  scanWindow: window,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) => _CameraError(error: error),
                ),
              ),
              Positioned.fill(child: CustomPaint(painter: _DimOutside(window))),
              Positioned.fromRect(
                rect: window,
                child: AnimatedBuilder(
                  animation: _line,
                  builder: (context, _) => Align(
                    alignment: Alignment(0, _line.value * 2 - 1),
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        boxShadow: [
                          BoxShadow(
                              color: AppColors.success.withValues(alpha: 0.6), blurRadius: 12),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 24,
                right: 24,
                top: window.bottom + 24,
                child: Column(
                  children: [
                    const Text(
                      'Point the camera at the QR code on your teacher\'s screen',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Read on your phone with ML Kit. No photo is uploaded.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _hint == null
                          ? const SizedBox.shrink()
                          : Padding(
                              key: ValueKey(_hint),
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _hint!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: AppColors.danger),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Darkens everything outside the scan window and draws its rounded border.
class _DimOutside extends CustomPainter {
  _DimOutside(this.window);
  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(window, const Radius.circular(20));
    final outside = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(r)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(outside, Paint()..color = Colors.black.withValues(alpha: 0.55));
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = AppColors.primary,
    );
  }

  @override
  bool shouldRepaint(_DimOutside old) => old.window != window;
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error});
  final MobileScannerException error;

  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          denied
              ? 'Camera permission is off. Allow it in settings, or type the code.'
              : 'Camera is not available. Type the code instead.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
      ),
    );
  }
}
