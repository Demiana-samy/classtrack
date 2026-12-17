import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Horizontal "no!" shake (EXPLICIT animation, assignment P5).
///
/// An [AnimationController] + `Tween<double>` (0 -> 1) is mapped to a damped
/// sine wave. It plays once when the widget appears ([shakeOnMount]) and
/// again every time [trigger] changes, e.g. a new error message.
class Shake extends StatefulWidget {
  const Shake({
    super.key,
    required this.child,
    this.trigger,
    this.shakeOnMount = false,
    this.distance = 12,
    this.duration = const Duration(milliseconds: 550),
  });

  final Widget child;
  final Object? trigger;
  final bool shakeOnMount;
  final double distance;
  final Duration duration;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _controller =
      AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _progress = Tween<double>(begin: 0, end: 1)
      .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    if (widget.shakeOnMount) _controller.forward();
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.trigger != null && widget.trigger != old.trigger) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _progress,
      builder: (context, child) {
        final t = _progress.value;
        // 3 swings that get smaller (damped).
        final dx = math.sin(t * math.pi * 6) * widget.distance * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}
