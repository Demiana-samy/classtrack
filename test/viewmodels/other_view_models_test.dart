import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/live_dashboard_view_model.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/start_session_view_model.dart';
import 'package:classtrack/features/auth/presentation/viewmodels/auth_view_model.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';
import 'package:classtrack/features/classes/domain/logic/join_code.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/create_class_view_model.dart';
import 'package:classtrack/features/classes/presentation/viewmodels/join_class_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_repositories.dart';
import '../helpers/test_data.dart';

void main() {
  group('StartSessionViewModel (FR3)', () {
    late FakeSessionRepository sessions;
    late StartSessionViewModel vm;

    setUp(() {
      sessions = FakeSessionRepository();
      vm = StartSessionViewModel(sessions, FakeLocationRepository());
    });
    tearDown(() => vm.close());

    test('radius is clamped to 10..500 m', () {
      vm.setRadius(5);
      expect(vm.state.radius, AppConstants.minRadiusMeters);
      vm.setRadius(9000);
      expect(vm.state.radius, AppConstants.maxRadiusMeters);
    });

    test('quiz mode cannot start without 5 valid questions', () async {
      await vm.init(classId: 'c-mp');
      vm.setMode(Modes.quiz);
      await vm.start();
      expect(vm.state.error, 'Build the 5 quiz questions before starting.');
      expect(sessions.startCalls, isEmpty);
    });

    test('start sends the teacher GPS position, radius and quiz to the server', () async {
      await vm.init(classId: 'c-mp', questions: fiveQuestions());
      vm.setRadius(25);
      await vm.start();
      final call = sessions.startCalls.single;
      expect(call.mode, Modes.quiz);
      expect(call.radius, 25);
      expect(call.center.latitude, teacherLat);
      expect(call.quizCount, 5);
      expect(vm.state.sessionId, 'session-1');
    });

    test('a server error is shown as a message', () async {
      sessions.startFailure = const AppFailure('A session is already running for this class.');
      await vm.init(classId: 'c-mp');
      await vm.start();
      expect(vm.state.error, 'A session is already running for this class.');
      expect(vm.state.isStarting, isFalse);
    });
  });

  group('JoinClassViewModel (FR2 + AI QR)', () {
    late FakeClassRepository classes;
    late JoinClassViewModel vm;

    setUp(() {
      classes = FakeClassRepository()
        ..validCodes = {'MP4K9X': const ClassInfo(id: 'c-mp', name: 'Mobile Programming')};
      vm = JoinClassViewModel(classes);
    });
    tearDown(() => vm.close());

    test('a scanned ClassTrack QR joins the class and keeps the scan time', () async {
      final ok = await vm.joinFromQr(
        JoinCode.toQrPayload('MP4K9X'),
        scanTime: const Duration(milliseconds: 180),
      );
      expect(ok, isTrue);
      expect(classes.joinedCodes, ['MP4K9X']);
      expect(vm.state.status, JoinStatus.joined);
      expect(vm.state.className, 'Mobile Programming');
      expect(vm.state.scanTime, const Duration(milliseconds: 180));
    });

    test('a QR that is not a class code is refused before calling the server', () async {
      final ok = await vm.joinFromQr('https://example.com');
      expect(ok, isFalse);
      expect(classes.joinedCodes, isEmpty);
      expect(vm.state.error, 'This QR code is not a ClassTrack class code.');
    });

    test('a wrong typed code shows the server message', () async {
      vm.setCode('zzzzzz');
      await vm.join();
      expect(vm.state.status, JoinStatus.failed);
      expect(vm.state.error, 'That class code is not valid.');
    });
  });

  group('CreateClassViewModel', () {
    test('needs name and semester, then saves with the shown join code', () async {
      final classes = FakeClassRepository();
      final vm = CreateClassViewModel(classes, newCode: () => 'MP4K9X');
      await vm.create(name: ' ', semester: 'Fall', teacherId: 't');
      expect(vm.state.error, isNotNull);
      await vm.create(name: 'Mobile', semester: 'Fall', teacherId: 't');
      expect(classes.created, ['MP4K9X']);
      expect(vm.state.createdClassId, 'new-class');
      await vm.close();
    });
  });

  group('LiveDashboardViewModel (FR8, real-time stream)', () {
    test('the present count updates every time the stream emits', () async {
      final sessions = FakeSessionRepository()..session = openSession();
      final attendance = FakeAttendanceRepository();
      final classes = FakeClassRepository()
        ..students = const [
          StudentInfo(id: 'a', name: 'Ahmed'),
          StudentInfo(id: 's', name: 'Sara'),
        ];
      final vm = LiveDashboardViewModel(sessions, attendance, classes);
      await vm.init(sessionId: 'session-1', teacherId: 'tea-1');
      await pumpEventQueue();
      expect(vm.state.presentCount, 0);

      AttendanceRecord r(String id) => AttendanceRecord(
          sessionId: 'session-1', studentId: id, classId: 'c-mp', status: 'present');
      attendance.recordsStream.add([r('a')]);
      await pumpEventQueue();
      expect(vm.state.presentCount, 1);
      attendance.recordsStream.add([r('a'), r('s')]);
      await pumpEventQueue();
      expect(vm.state.presentCount, 2);
      expect(vm.state.enrolledCount, 2);

      await vm.endSession();
      expect(sessions.closeCalls, 1);
      expect(vm.state.isOpen, isFalse);
      await vm.close();
    });

    test('when the 2 minutes are over the stored status becomes closed, once', () async {
      final sessions = FakeSessionRepository()
        ..session = openSession(now: DateTime.now().subtract(const Duration(minutes: 3)));
      final vm =
          LiveDashboardViewModel(sessions, FakeAttendanceRepository(), FakeClassRepository());
      await vm.init(sessionId: 'session-1', teacherId: 'tea-1');
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      expect(sessions.closeCalls, 1);
      await vm.close();
    });
  });

  group('AuthViewModel (FR1)', () {
    test('login opens the account, a wrong password shows the message', () async {
      final repo = FakeAuthRepository()..current = testStudent;
      final vm = AuthViewModel(repo);
      await vm.login('demiana@university.edu', 'secret1');
      expect(vm.state.status, AuthStatus.authenticated);
      expect(vm.state.user?.studentId, '20231234');

      repo.failure = const AppFailure('Incorrect email or password.');
      await vm.login('demiana@university.edu', 'wrong');
      expect(vm.state.status, AuthStatus.unauthenticated);
      expect(vm.state.error, 'Incorrect email or password.');
      await vm.close();
    });
  });
}
