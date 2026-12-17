import 'package:flutter/material.dart';

/// A number that counts up/down to its new value (IMPLICIT animation:
/// `TweenAnimationBuilder` + `IntTween`). Used for live counters.
class AnimatedCount extends StatelessWidget {
  const AnimatedCount({super.key, required this.value, this.style});

  final int value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOut,
      builder: (context, v, _) => Text('$v', style: style),
    );
  }
}
