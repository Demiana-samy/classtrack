import 'package:flutter/material.dart';
import 'package:classtrack/core/animations/pulse.dart';
import 'package:classtrack/core/router/app_routes.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';

String _mmss(Duration d) {
  final s = d.inSeconds.clamp(0, 99 * 60);
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// A running session or quiz. Used by Student Home and the student class page.
class LiveSessionCard extends StatelessWidget {
  const LiveSessionCard({
    super.key,
    required this.session,
    required this.className,
    required this.remaining,
  });

  final AttendanceSession session;
  final String className;
  final Duration remaining;

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.of(context).pushNamed(AppRoutes.activeSession, arguments: session.id);

    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.success),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const PulsingDot(color: AppColors.success, size: 8),
                  const SizedBox(width: 10),
                  Text(
                    session.isQuiz ? 'Quiz session active' : 'Session active',
                    style: const TextStyle(color: AppColors.success),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(className, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    _mmss(remaining),
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: open,
                    child: const Text('Open'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Open it to punch in. Your location is checked when you tap.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
