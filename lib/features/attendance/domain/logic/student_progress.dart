import 'package:equatable/equatable.dart';
import 'package:classtrack/core/constants/app_constants.dart';

enum RiskLevel { onTrack, watch, atRisk }

/// One finished session, from one student's side.
class SessionMark extends Equatable {
  const SessionMark({required this.status, this.quizScore});

  final String status; // present | rejected | absent
  final int? quizScore;

  @override
  List<Object?> get props => [status, quizScore];
}

/// How one student is doing in one class. Pure Dart, unit tested.
///
/// * At risk: absent in 2 or more sessions AND in more than 25% of them.
/// * Keep an eye: the next absence would pass 25%, or the quiz grades are low
///   or dropping.
/// A rejected attempt (outside the room) counts as an absence.
class StudentProgress extends Equatable {
  const StudentProgress._({
    required this.sessions,
    required this.attended,
    required this.quizScores,
    required this.level,
    required this.reasons,
  });

  final int sessions;
  final int attended;

  /// Oldest first.
  final List<int> quizScores;
  final RiskLevel level;

  /// Short sentences, e.g. "Missed 3 of 8 sessions".
  final List<String> reasons;

  int get missed => sessions - attended;
  double? get attendanceRate => sessions == 0 ? null : attended / sessions;
  double? get quizAverage => quizScores.isEmpty ? null : _avg(quizScores);

  static double _avg(List<int> l) => l.reduce((a, b) => a + b) / l.length;

  static bool _overLimit(int missed, int sessions) =>
      missed >= 2 && missed * 100 > AppConstants.maxAbsencePercent * sessions;

  /// [marks] oldest first.
  factory StudentProgress.of(List<SessionMark> marks) {
    const max = AppConstants.quizQuestionCount;
    final sessions = marks.length;
    final attended = marks.where((m) => m.status == 'present').length;
    final missed = sessions - attended;
    final scores = [
      for (final m in marks)
        if (m.status == 'present' && m.quizScore != null) m.quizScore!,
    ];

    final over = _overLimit(missed, sessions);
    final close = !over && missed >= 2 && _overLimit(missed + 1, sessions + 1);

    String? quiz;
    if (scores.length >= 2) {
      final before = _avg(scores.sublist(0, scores.length - 1));
      if (scores.length >= 3 && scores.last <= before - 2) {
        quiz = 'Quiz grades are dropping: ${scores.last}/$max, was ${before.toStringAsFixed(1)}';
      } else if (_avg(scores.sublist(scores.length - 2)) < max / 2) {
        quiz = 'Low grades in the last 2 quizzes';
      }
    }

    return StudentProgress._(
      sessions: sessions,
      attended: attended,
      quizScores: scores,
      level: over || (close && quiz != null)
          ? RiskLevel.atRisk
          : close || quiz != null
              ? RiskLevel.watch
              : RiskLevel.onTrack,
      reasons: [
        if (over || close) 'Missed $missed of $sessions sessions',
        if (close) 'One more absence passes the ${AppConstants.maxAbsencePercent}% limit',
        if (quiz != null) quiz,
      ],
    );
  }

  @override
  List<Object?> get props => [sessions, attended, quizScores, level, reasons];
}
