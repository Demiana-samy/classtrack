import 'package:flutter/material.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/theme/app_theme.dart';
import 'package:classtrack/core/widgets/status_chip.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/logic/student_progress.dart';

Color riskColor(RiskLevel level) => switch (level) {
      RiskLevel.onTrack => AppColors.success,
      RiskLevel.watch => AppColors.warning,
      RiskLevel.atRisk => AppColors.danger,
    };

class RiskChip extends StatelessWidget {
  const RiskChip({super.key, required this.level});

  final RiskLevel level;

  @override
  Widget build(BuildContext context) =>
      StatusChip(label: ClassReport.riskLabels[level]!, color: riskColor(level));
}

/// Attendance as a ring that fills in (implicit animation).
class AttendanceRing extends StatelessWidget {
  const AttendanceRing({super.key, required this.progress, this.size = 56});

  final StudentProgress progress;
  final double size;

  @override
  Widget build(BuildContext context) {
    final rate = progress.attendanceRate ?? 1;
    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: rate),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          fit: StackFit.expand,
          children: [
            CircularProgressIndicator(
              value: v,
              strokeWidth: 5,
              strokeCap: StrokeCap.round,
              backgroundColor: AppColors.border,
              color: riskColor(progress.level),
            ),
            Center(
              child: Text(
                '${(v * 100).round()}%',
                style: TextStyle(fontSize: size / 4.2, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The student's own friendly reminder. Nothing is shown while all is well.
class StudentReminderCard extends StatelessWidget {
  const StudentReminderCard({super.key, required this.progress});

  final StudentProgress progress;

  @override
  Widget build(BuildContext context) {
    if (progress.level == RiskLevel.onTrack) return const SizedBox.shrink();
    final atRisk = progress.level == RiskLevel.atRisk;
    final color = riskColor(progress.level);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withValues(alpha: 0.20), AppColors.card],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AttendanceRing(progress: progress),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  atRisk ? "Let's get you back on track" : 'A small heads-up',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                for (final r in progress.reasons)
                  Text(r, style: const TextStyle(color: AppColors.muted, height: 1.4)),
                const SizedBox(height: 4),
                Text(
                  progress.reasons.any((r) => r.startsWith('Missed'))
                      ? 'Every session from now on brings it up.'
                      : 'Go over the last lectures before the next quiz.',
                  style: TextStyle(color: color, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Teacher: tap a student to see why.
void showStudentProgress(BuildContext context, ClassReportRow row) {
  final p = row.progress;
  const max = AppConstants.quizQuestionCount;
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.bg,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AttendanceRing(progress: p, size: 68),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        row.student.name,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                      ),
                      Text(row.student.studentNumber,
                          style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 6),
                      RiskChip(level: p.level),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Attended ${p.attended} of ${p.sessions} sessions'),
            if (p.quizAverage != null) ...[
              const SizedBox(height: 4),
              Text('Quiz average ${p.quizAverage!.toStringAsFixed(1)}/$max'),
              const SizedBox(height: 12),
              _QuizBars(scores: p.quizScores),
            ],
            if (p.reasons.isNotEmpty) ...[
              const SizedBox(height: 16),
              for (final r in p.reasons)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 18, color: riskColor(p.level)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(r)),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Last quiz grades, oldest on the left.
class _QuizBars extends StatelessWidget {
  const _QuizBars({required this.scores});

  final List<int> scores;

  @override
  Widget build(BuildContext context) {
    final last = scores.length > 10 ? scores.sublist(scores.length - 10) : scores;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final s in last)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$s', style: const TextStyle(fontSize: 12)),
                const SizedBox(height: 2),
                Container(
                  width: 16,
                  height: 6 + 48 * s / AppConstants.quizQuestionCount,
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
