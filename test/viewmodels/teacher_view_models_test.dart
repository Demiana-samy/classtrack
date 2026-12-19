import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report_loader.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/session_results_view_model.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/class_details_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/teacher_classes_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_repositories.dart';
import '../helpers/test_data.dart';

void main() {
  const mp = ClassInfo(id: 'c-mp', name: 'Mobile Programming', joinCode: 'MP4K9X');
  const students = [
    StudentInfo(id: 'a', name: 'Ahmed'),
    StudentInfo(id: 's', name: 'Sara'),
    StudentInfo(id: 'l', name: 'Ali'),
  ];

  test('TeacherClassesViewModel lists my classes with student counts', () async {
    final classes = FakeClassRepository()
      ..classes = [mp]
      ..students = students;
    final vm = TeacherClassesViewModel(classes);
    await vm.init('tea-1');
    await pumpEventQueue();
    expect(vm.state.status, TeacherClassesStatus.ready);
    expect(vm.state.classes.single.name, 'Mobile Programming');
    expect(vm.state.studentCounts['c-mp'], 3);
    await vm.close();
  });

  test('ClassDetailsViewModel loads info, roster and sessions; missing class = not found',
      () async {
    final classes = FakeClassRepository()
      ..classes = [mp]
      ..students = students;
    final sessions = FakeSessionRepository()..session = openSession();
    final report =
        ClassReportLoader(classes, sessions, FakeAttendanceRepository(), FakeResultsExporter());
    final vm = ClassDetailsViewModel(classes, sessions, report);
    await vm.init('c-mp', teacherId: 'tea-1');
    await pumpEventQueue();
    expect(vm.state.info?.joinCode, 'MP4K9X');
    expect(vm.state.students, hasLength(3));
    expect(vm.state.sessions, hasLength(1));
    await vm.close();

    final missing = ClassDetailsViewModel(classes, sessions, report);
    await missing.init('nope', teacherId: 'tea-1');
    expect(missing.state.status, ClassDetailsStatus.notFound);
    await missing.close();
  });

  test('SessionResultsViewModel: present, rejected and absent after the session closes', () async {
    final classes = FakeClassRepository()
      ..classes = [mp]
      ..students = students;
    final sessions = FakeSessionRepository()
      ..session = openSession(mode: Modes.quiz, now: DateTime(2026, 9, 22, 9, 0, 28)).closed();
    final attendance = FakeAttendanceRepository()
      ..records = const [
        AttendanceRecord(
          sessionId: 'session-1',
          studentId: 'a',
          classId: 'c-mp',
          status: 'present',
          distance: 18,
          quizScore: 4,
          quizSubmitted: true,
        ),
        AttendanceRecord(
          sessionId: 'session-1',
          studentId: 's',
          classId: 'c-mp',
          status: 'rejected',
          distance: 124,
          quizScore: 5,
          quizSubmitted: true,
        ),
      ];
    final exporter = FakeResultsExporter();
    final vm = SessionResultsViewModel(
        sessions, attendance, classes, ClassReportLoader(classes, sessions, attendance, exporter));
    await vm.load(sessionId: 'session-1', teacherId: 'tea-1');
    final r = vm.state.results!;
    expect(vm.state.className, 'Mobile Programming');
    expect([r.present, r.rejected, r.absent], [1, 1, 1]);

    expect(await vm.exportExcel('tea-1'), 'Excel file saved with all 1 sessions.');
    expect(exporter.exported.single.rows, hasLength(3));
    exporter.saved = false;
    expect(await vm.exportExcel('tea-1'), isNull, reason: 'the teacher cancelled');
    exporter.failure = const AppFailure('Could not save the Excel file. Try again.');
    expect(await vm.exportExcel('tea-1'), 'Could not save the Excel file. Try again.');
    await vm.close();
  });
}
