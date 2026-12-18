import 'package:flutter/material.dart';
import 'package:classtrack/core/animations/animated_count.dart';
import 'package:classtrack/core/animations/shake.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/router/app_routes.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/primary_button.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';

/// Extra payload for [AppRoutes.result]. Teammates pass this; do not edit the router.
class ResultArgs {
  const ResultArgs({
    required this.accepted,
    this.reason,
    this.distance,
    this.radius,
    this.score,
  });

  final bool accepted;
  final String? reason;
  final double? distance;
  final int? radius;
  final int? score;
}

/// #15 Result — owner: Leader
class ResultScreen extends StatelessWidget {
  const ResultScreen({
    super.key,
    required this.accepted,
    this.reason,
    this.distance,
    this.radius,
    this.score,
  });

  final bool accepted;
  final String? reason;
  final double? distance;
  final int? radius;
  final int? score;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              if (accepted)
                const _AcceptedMark()
              else
                const Shake(shakeOnMount: true, child: _RejectedMark()),
              const SizedBox(height: 24),
              Text(
                accepted ? 'Accepted' : 'Not accepted',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
              ),
              if (!accepted) ...[
                const SizedBox(height: 8),
                Text(
                  AttendanceReasons.message(reason),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 16, height: 1.4),
                ),
              ],
              if (distance != null) ...[
                const SizedBox(height: 16),
                Text(
                  AttendanceReasons.distanceLine(distance!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16),
                ),
              ],
              if (radius != null) ...[
                const SizedBox(height: 6),
                Text(
                  AttendanceReasons.radiusLine(radius!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted, fontSize: 16),
                ),
              ],
              if (accepted && score != null) ...[
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedCount(
                      value: score!,
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
                    ),
                    const Text(
                      '/${AppConstants.quizQuestionCount}',
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ],
              const Spacer(),
              PrimaryButton(
                label: 'Back to home',
                onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                  AppRoutes.studentHome,
                  (route) => false,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RejectedMark extends StatelessWidget {
  const _RejectedMark();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: AppColors.card,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.danger, width: 2),
      ),
      child: const Icon(Icons.close, size: 56, color: AppColors.danger),
    );
  }
}

class _AcceptedMark extends StatefulWidget {
  const _AcceptedMark();

  @override
  State<_AcceptedMark> createState() => _AcceptedMarkState();
}

class _AcceptedMarkState extends State<_AcceptedMark> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  )..forward();

  /// Explicit animation: AnimationController + Tween (0 -> 1) with an elastic curve.
  late final Animation<double> _scale = Tween<double>(begin: 0, end: 1).animate(
    CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
  );
  late final Animation<double> _fade = Tween<double>(begin: 0, end: 1).animate(
    CurvedAnimation(parent: _controller, curve: const Interval(0, 0.4)),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: FadeTransition(
        opacity: _fade,
        child: Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            color: AppColors.card,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.success, width: 2),
          ),
          child: const Icon(Icons.check, size: 56, color: AppColors.success),
        ),
      ),
    );
  }
}
