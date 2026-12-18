import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:classtrack/core/theme/app_theme.dart';

/// Circular countdown (EXPLICIT animation, assignment P5).
///
/// An [AnimationController] (with `vsync`) drives a `Tween<double>` from the
/// current fraction down to 0 over the remaining time, so the arc shrinks
/// smoothly at 60 fps instead of jumping once per second. The colour fades
/// green -> orange -> red. The label always shows [remaining], which the
/// parent computes from the server `expiryTime`, so the phone clock never
/// decides when the session ends.
class CountdownRing extends StatefulWidget {
  const CountdownRing({
    super.key,
    required this.remaining,
    required this.total,
    this.size = 160,
  });

  final Duration remaining;
  final Duration total;
  final double size;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late Animation<double> _fraction;
  Duration _syncedRemaining = Duration.zero;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(CountdownRing old) {
    super.didUpdateWidget(old);
    // Restart only when the server time and the animation drift apart (> 1 s),
    // e.g. the teacher ended the session early or the app was in background.
    final predicted = _syncedRemaining * (1 - _controller.value);
    final drift = (predicted - widget.remaining).inMilliseconds.abs();
    if (old.total != widget.total || drift > 1000) _sync();
  }

  double _fractionOf(Duration d) => widget.total.inMilliseconds == 0
      ? 0
      : (d.inMilliseconds / widget.total.inMilliseconds).clamp(0.0, 1.0);

  void _sync() {
    _syncedRemaining = widget.remaining;
    _fraction = Tween<double>(begin: _fractionOf(widget.remaining), end: 0).animate(_controller);
    if (widget.remaining > Duration.zero) {
      _controller
        ..duration = widget.remaining
        ..forward(from: 0);
    } else {
      _controller.stop();
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose(); // always release the ticker
    super.dispose();
  }

  static Color colorFor(double fraction) {
    if (fraction > 0.5) {
      return Color.lerp(AppColors.warning, AppColors.success, (fraction - 0.5) * 2)!;
    }
    if (fraction > 0.2) {
      return Color.lerp(AppColors.danger, AppColors.warning, (fraction - 0.2) / 0.3)!;
    }
    return AppColors.danger;
  }

  String get _label {
    final s = widget.remaining.inSeconds.clamp(0, 99 * 60);
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final r = (s % 60).toString().padLeft(2, '0');
    return '$m:$r';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final f = _fraction.value;
          return CustomPaint(painter: _RingPainter(f, colorFor(f)), child: child);
        },
        child: Center(
          child: Text(
            _label,
            key: const Key('countdown-label'),
            style: TextStyle(
              fontSize: widget.size * 0.22,
              fontWeight: FontWeight.w500,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.fraction, this.color);
  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.07;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = AppColors.border;
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction || old.color != color;
}
