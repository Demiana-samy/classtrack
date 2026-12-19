import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/data/repositories/excel_results_exporter.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/logic/session_results.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_data.dart';

void main() {
  final results = SessionResults.build(
    session: openSession(mode: Modes.quiz, now: DateTime(2026, 12, 19, 10, 30, 28)),
    students: const [
      StudentInfo(id: 'a', name: 'ديميانة', studentNumber: '0024001'),
      StudentInfo(id: 'b', name: 'Ali', studentNumber: '2024002'),
    ],
    records: const [
      AttendanceRecord(
        sessionId: 'session-1',
        studentId: 'a',
        classId: 'c-mp',
        status: 'present',
        distance: 22.2,
        quizScore: 4,
        quizSubmitted: true,
      ),
    ],
  );

  test('the file opens as Excel: header, one row per student, Arabic names, IDs keep zeros', () {
    final sheet = Excel.decodeBytes(
      ExcelResultsExporter.buildBytes(results, 'Mobile Programming'),
    )['Attendance'];
    final rows =
        sheet.rows.map((r) => r.map((c) => c?.value?.toString() ?? '').toList()).toList();
    expect(rows, [
      ['Class', 'Session ID', 'Student', 'Student ID', 'Distance (m)', 'Quiz', 'Score', 'Attendance'],
      ['Mobile Programming', 'session-1', 'ديميانة', '0024001', '22', 'Submitted', '4/5', 'Present'],
      ['Mobile Programming', 'session-1', 'Ali', '2024002', '', 'Not submitted', '', 'Absent'],
    ]);
  });

  test('file name: class and date, without characters Windows refuses', () {
    expect(ExcelResultsExporter.fileName(results, 'IoT: A/B'), 'IoT  A B 2026-12-19 10-30.xlsx');
    expect(ExcelResultsExporter.fileName(results, ''), 'Attendance 2026-12-19 10-30.xlsx');
  });
}
