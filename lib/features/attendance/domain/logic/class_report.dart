import 'package:equatable/equatable.dart';
import 'package:intl/intl.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/logic/student_progress.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';

class ClassReportRow extends Equatable {
  const ClassReportRow({required this.student, required this.marks, required this.progress});

  final StudentInfo student;

  /// One per session of the report; null = the student had not joined yet.
  final List<SessionMark?> marks;
  final StudentProgress progress;

  @override
  List<Object?> get props => [student, marks, progress];
}

/// The whole class in one table: a row per student, a column per finished
/// session. Used by the Excel file and by the "needs attention" list.
class ClassReport extends Equatable {
  const ClassReport({required this.sessions, required this.rows});

  /// Oldest first, so a new session is always a new column on the right.
  final List<AttendanceSession> sessions;
  final List<ClassReportRow> rows;

  static ClassReport build({
    required List<AttendanceSession> sessions,
    required List<StudentInfo> students,
    required List<AttendanceRecord> records,
    required DateTime now,
  }) {
    final done = sessions.where((s) => !s.isOpenAt(now)).toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    final bySession = {for (final r in records) (r.sessionId, r.studentId): r};

    final rows = [
      for (final s in students)
        () {
          final marks = [
            for (final x in done) _mark(x, s, bySession[(x.id, s.id)]),
          ];
          return ClassReportRow(
            student: s,
            marks: marks,
            progress: StudentProgress.of(marks.whereType<SessionMark>().toList()),
          );
        }(),
    ]..sort((a, b) => a.student.name.toLowerCase().compareTo(b.student.name.toLowerCase()));
    return ClassReport(sessions: done, rows: rows);
  }

  static SessionMark? _mark(AttendanceSession x, StudentInfo s, AttendanceRecord? r) {
    if (r != null) return SessionMark(status: r.status, quizScore: r.quizScore);
    if (s.joinedAt != null && s.joinedAt!.isAfter(x.startTime)) return null;
    return const SessionMark(status: 'absent');
  }

  StudentProgress? progressOf(String studentId) {
    for (final r in rows) {
      if (r.student.id == studentId) return r.progress;
    }
    return null;
  }

  static const riskLabels = {
    RiskLevel.onTrack: 'On track',
    RiskLevel.watch: 'Keep an eye',
    RiskLevel.atRisk: 'At risk',
  };

  List<List<Object?>> toTable() {
    const max = AppConstants.quizQuestionCount;
    final date = DateFormat('d MMM yyyy HH:mm');
    return [
      [
        'Student',
        'Student ID',
        'Attended',
        'Sessions',
        'Attendance %',
        'Quiz average (of $max)',
        'Status',
        for (final s in sessions) '${date.format(s.startTime)}${s.isQuiz ? ' (Quiz)' : ''}',
      ],
      for (final r in rows)
        [
          r.student.name,
          r.student.studentNumber,
          r.progress.attended,
          r.progress.sessions,
          if (r.progress.attendanceRate case final rate?) (rate * 100).round() else null,
          if (r.progress.quizAverage case final avg?) (avg * 10).round() / 10 else null,
          riskLabels[r.progress.level],
          for (final m in r.marks) _cell(m),
        ],
    ];
  }

  static String? _cell(SessionMark? m) {
    if (m == null) return 'Not joined yet';
    final score = m.quizScore == null ? '' : ' ${m.quizScore}/${AppConstants.quizQuestionCount}';
    return switch (m.status) {
      'present' => 'Present$score',
      'rejected' => 'Rejected$score',
      _ => 'Absent',
    };
  }

  @override
  List<Object?> get props => [sessions, rows];
}
