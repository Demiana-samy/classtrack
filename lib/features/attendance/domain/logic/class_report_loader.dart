import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/attendance/domain/repositories/results_exporter.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/classes/domain/repositories/class_repository.dart';

/// Reads a class and builds its [ClassReport]. Shared by Class Details and
/// Session Results, so both export the same file.
class ClassReportLoader {
  const ClassReportLoader(this._classes, this._sessions, this._attendance, this._exporter);

  final ClassRepository _classes;
  final SessionRepository _sessions;
  final AttendanceRepository _attendance;
  final ResultsExporter _exporter;

  Future<ClassReport> load({required String classId, required String teacherId}) async {
    final sessions = _sessions.fetchSessionHistory(classId);
    final students = _classes.fetchClassStudents(classId);
    final records = _attendance.fetchClassRecords(classId, teacherId: teacherId);
    await Future.wait([sessions, students, records]);
    return ClassReport.build(
      sessions: await sessions,
      students: await students,
      records: await records,
      now: DateTime.now(),
    );
  }

  /// Always reads again first, so the file has every session up to now.
  /// Returns the message to show, or null when the teacher cancelled.
  Future<String?> exportExcel({
    required String classId,
    required String teacherId,
    required String className,
  }) async {
    try {
      final report = await load(classId: classId, teacherId: teacherId);
      if (report.sessions.isEmpty) return 'No finished session to export yet.';
      final saved = await _exporter.saveExcel(report, className: className);
      return saved ? 'Excel file saved with all ${report.sessions.length} sessions.' : null;
    } on AppFailure catch (e) {
      return e.message;
    }
  }
}
