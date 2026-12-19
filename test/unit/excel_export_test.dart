import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/data/repositories/excel_results_exporter.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AttendanceSession session(String id, DateTime start, {String mode = Modes.punchIn}) =>
      AttendanceSession(
        id: id,
        classId: 'c',
        mode: mode,
        radius: 50,
        startTime: start,
        expiryTime: start.add(const Duration(minutes: 2)),
        status: 'active',
      );
  final first = session('s1', DateTime(2026, 12, 5, 10));
  final quiz = session('s2', DateTime(2026, 12, 12, 10, 30), mode: Modes.quiz);
  final running = session('s3', DateTime(2026, 12, 19, 9, 59));
  final students = [
    const StudentInfo(id: 'a', name: 'ديميانة', studentNumber: '0024001'),
    StudentInfo(id: 'b', name: 'Ali', studentNumber: '2024002', joinedAt: DateTime(2026, 12, 10)),
  ];
  const records = [
    AttendanceRecord(sessionId: 's1', studentId: 'a', classId: 'c', status: 'present'),
    AttendanceRecord(
        sessionId: 's2', studentId: 'a', classId: 'c', status: 'present', quizScore: 4),
  ];
  ClassReport report(List<AttendanceSession> sessions) => ClassReport.build(
        sessions: sessions,
        students: students,
        records: records,
        now: DateTime(2026, 12, 19, 10),
      );

  test('one file for the class: a row per student and a new column per session', () {
    final one = report([first]).toTable();
    final two = report([quiz, running, first]).toTable(); // newest first, like Firestore
    expect(one.first.length + 1, two.first.length, reason: 'the running session is not there yet');
    expect(two.first.sublist(7), ['5 Dec 2026 10:00', '12 Dec 2026 10:30 (Quiz)']);

    final sheet =
        Excel.decodeBytes(ExcelResultsExporter.buildBytes(report([quiz, first])))['Attendance'];
    final rows = sheet.rows.map((r) => r.map((c) => c?.value?.toString() ?? '').toList()).toList();
    expect(rows.skip(1), [
      ['Ali', '2024002', '0', '1', '0', '', 'On track', 'Not joined yet', 'Absent'],
      ['ديميانة', '0024001', '2', '2', '100', '4', 'On track', 'Present', 'Present 4/5'],
    ]);
  });

  test('file name: the same for every export, without characters Windows refuses', () {
    expect(ExcelResultsExporter.fileName('IoT: A/B'), 'IoT  A B attendance.xlsx');
    expect(ExcelResultsExporter.fileName(''), 'Class attendance.xlsx');
  });
}
