import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/entities/location_failure.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/active_session_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../fakes/fake_repositories.dart';
import '../helpers/test_data.dart';

void main() {
  late FakeSessionRepository sessions;
  late FakeAttendanceRepository attendance;
  late FakeLocationRepository location;
  late FakeClassRepository classes;
  late ActiveSessionViewModel vm;

  setUp(() {
    sessions = FakeSessionRepository()..session = openSession();
    attendance = FakeAttendanceRepository();
    location = FakeLocationRepository();
    classes = FakeClassRepository();
    vm = ActiveSessionViewModel(sessions, attendance, location, classes);
  });

  tearDown(() => vm.close());

  Future<void> ready() async {
    await vm.init('session-1');
    await pumpEventQueue();
  }

  test('loads the live session and shows the distance to the teacher (FR4)', () async {
    location.position = const GeoPosition(latitude: teacherLat + 0.0002, longitude: teacherLng);
    await ready();
    expect(vm.state.status, ActiveSessionStatus.ready);
    expect(vm.state.isOpen, isTrue);
    expect(vm.state.distance, closeTo(22.2, 0.5));
    expect(vm.state.looksInside, isTrue);
  });

  test('punch in sends the GPS fix to the server and shows "accepted"', () async {
    await ready();
    await vm.punchIn();
    expect(attendance.submits, hasLength(1));
    expect(attendance.submits.single.position.latitude, teacherLat);
    expect(vm.state.result?.accepted, isTrue);
  });

  test(
      'one record per student: after "present" the button is disabled and a second tap does nothing',
      () async {
    await ready();
    await vm.punchIn();
    expect(vm.state.canAct, isFalse);
    await vm.punchIn();
    expect(attendance.submits, hasLength(1));
  });

  test('rejected by the server (out of range) is shown, never decided on the phone', () async {
    attendance.result = FakeAttendanceRepository.outOfRange;
    await ready();
    await vm.punchIn();
    expect(vm.state.result?.accepted, isFalse);
    expect(vm.state.result?.reason, 'out_of_range');
  });

  test('GPS off shows a clear message and offers settings (NFR3)', () async {
    await ready();
    location.failure = const LocationFailure('Location is turned off.', LocationProblem.serviceOff);
    await vm.punchIn();
    expect(vm.state.message, 'Location is turned off.');
    expect(vm.state.settingsProblem, LocationProblem.serviceOff);
    expect(attendance.submits, isEmpty);
    await vm.openLocationSettings();
    expect(location.opened, [LocationProblem.serviceOff]);
  });

  test('no internet: the failure message is shown, the app does not crash', () async {
    attendance.failure = const AppFailure('Could not reach the server.');
    await ready();
    await vm.punchIn();
    expect(vm.state.message, 'Could not reach the server.');
    expect(vm.state.isSubmitting, isFalse);
  });

  test('an expired session cannot be submitted', () async {
    final now = DateTime.now();
    sessions.session = openSession(now: now.subtract(const Duration(minutes: 3)));
    await ready();
    await vm.punchIn();
    expect(vm.state.message, 'This session has ended.');
    expect(attendance.submits, isEmpty);
  });

  test('quiz mode: loads 5 questions, then submits the 5 answers', () async {
    sessions.session = openSession(mode: Modes.quiz);
    sessions.questions = fiveQuestions();
    await ready();
    await vm.openQuiz();
    expect(vm.state.quizQuestions, hasLength(5));
    expect(vm.state.quizRequest, 1);
    await vm.submitQuiz([0, 1, 2, 3, 0]);
    expect(attendance.submits.single.answers, [0, 1, 2, 3, 0]);
  });
}
