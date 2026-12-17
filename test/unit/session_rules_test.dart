import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final start = DateTime(2026, 9, 22, 9);
  final session = AttendanceSession(
    id: 'ATT-2026-0922-001',
    classId: 'c-mp',
    mode: Modes.punchIn,
    radius: 50,
    startTime: start,
    expiryTime: start.add(const Duration(seconds: AppConstants.sessionDurationSeconds)),
    status: 'active',
  );

  group('Session expiry (exactly 2 minutes)', () {
    test('a session lasts exactly 120 seconds', () {
      expect(AppConstants.sessionDurationSeconds, 120);
      expect(session.expiryTime.difference(session.startTime), const Duration(minutes: 2));
    });

    test('open at 09:01:59, closed at 09:02:00 (expiry itself is too late)', () {
      expect(session.isOpenAt(start.add(const Duration(seconds: 119))), isTrue);
      expect(session.isOpenAt(start.add(const Duration(seconds: 120))), isFalse);
    });

    test('a session the teacher closed early is not open, even before expiry', () {
      expect(session.closed().isOpenAt(start.add(const Duration(seconds: 10))), isFalse);
    });

    test('remaining time counts down and never goes negative', () {
      expect(
          session.remainingAt(start.add(const Duration(seconds: 28))), const Duration(seconds: 92));
      expect(session.remainingAt(start.add(const Duration(minutes: 5))), Duration.zero);
    });
  });

  group('Server reason codes -> clear messages (NFR3)', () {
    test('every code has its own message', () {
      expect(AttendanceReasons.message('session_expired'), 'This session has ended.');
      expect(AttendanceReasons.message('not_enrolled'), 'You are not enrolled in this class.');
      expect(AttendanceReasons.message('out_of_range'), startsWith('Outside allowed area'));
      expect(AttendanceReasons.message('already_attended'), 'You already punched in.');
      expect(AttendanceReasons.message('mock_location'), contains('mock'));
      expect(AttendanceReasons.message('something_new'), 'Attendance was not accepted.');
    });
  });
}
