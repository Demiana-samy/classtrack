import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/presentation/viewmodels/attendance_history_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

AttendanceSession _session(String id, DateTime start) => AttendanceSession(
      id: id,
      classId: 'c1',
      mode: Modes.punchIn,
      radius: 50,
      startTime: start,
      expiryTime: start.add(const Duration(minutes: 2)),
      status: 'closed',
    );

void main() {
  final now = DateTime(2026, 9, 30, 12);

  test('present, rejected and absent rows, newest first', () {
    final entries = AttendanceHistoryViewModel.buildEntries(
      records: const [
        AttendanceRecord(
            sessionId: 's1', studentId: 'u', classId: 'c1', status: 'present', distance: 18),
        AttendanceRecord(
            sessionId: 's2', studentId: 'u', classId: 'c1', status: 'rejected', distance: 183),
      ],
      sessions: [
        _session('s1', DateTime(2026, 9, 22, 9)),
        _session('s2', DateTime(2026, 9, 21, 9)),
        _session('s3', DateTime(2026, 9, 20, 9)),
      ],
      classNames: const {'c1': 'Mobile Programming'},
      now: now,
    );
    expect(entries.map((e) => e.status), ['present', 'rejected', 'absent']);
    expect(entries.first.className, 'Mobile Programming');
  });

  test('a running session is not absent yet', () {
    final running = AttendanceSession(
      id: 'live',
      classId: 'c1',
      mode: Modes.punchIn,
      radius: 50,
      startTime: now.subtract(const Duration(seconds: 30)),
      expiryTime: now.add(const Duration(seconds: 90)),
      status: 'active',
    );
    final entries = AttendanceHistoryViewModel.buildEntries(
      records: const [],
      sessions: [running],
      classNames: const {},
      now: now,
    );
    expect(entries, isEmpty);
  });

  test('sessions before I joined the class are not absent', () {
    final entries = AttendanceHistoryViewModel.buildEntries(
      records: const [],
      sessions: [_session('old', DateTime(2026, 9, 1)), _session('new', DateTime(2026, 9, 25))],
      classNames: const {},
      joinedAt: {'c1': DateTime(2026, 9, 10)},
      now: now,
    );
    expect(entries.map((e) => e.sessionId), ['new']);
  });
}
