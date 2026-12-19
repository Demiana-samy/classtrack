import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/logic/attendance_check.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_data.dart';

const _near = GeoPosition(latitude: teacherLat + 0.0002, longitude: teacherLng);
const _far = GeoPosition(latitude: teacherLat + 0.0016, longitude: teacherLng);

void main() {
  test('inside the radius: present, distance with one decimal', () {
    final c = AttendanceCheck.of(session: openSession(), position: _near);
    expect(c.present, isTrue);
    expect(c.distance, 22.2);
  });

  test('outside the radius: rejected, and the attempt is still saved', () {
    final c = AttendanceCheck.of(session: openSession(), position: _far);
    expect(c.reason, AttendanceReasons.outOfRange);
    expect(c.canSave, isTrue);
  });

  test('mock GPS inside the radius: rejected', () {
    final c = AttendanceCheck.of(
      session: openSession(),
      position: GeoPosition(
          latitude: _near.latitude, longitude: _near.longitude, isMocked: true),
    );
    expect(c.reason, AttendanceReasons.mockLocation);
  });

  test('quiz: 5 answers are required before anything is saved', () {
    final quiz = openSession(mode: Modes.quiz);
    final short = AttendanceCheck.of(session: quiz, position: _near, answers: [0, 1, 2]);
    expect(short.reason, AttendanceReasons.quizIncomplete);
    expect(short.canSave, isFalse);
    expect(AttendanceCheck.of(session: quiz, position: _near).canSave, isFalse);
    expect(
      AttendanceCheck.of(session: quiz, position: _near, answers: [0, 1, 2, 3, 0]).present,
      isTrue,
    );
  });
}
