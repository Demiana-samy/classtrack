import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/logic/geo.dart';

/// Works out what to send for one attempt. Pure Dart, no Firebase.
///
/// This is not the security check: `firestore.rules` repeats it on Google's
/// servers and refuses a "present" record that does not deserve it.
class AttendanceCheck {
  const AttendanceCheck({required this.distance, this.reason});

  /// Meters to the teacher, one decimal.
  final double distance;

  /// Null = present. Otherwise the [AttendanceReasons] code of the rejection.
  final String? reason;

  bool get present => reason == null;

  /// Incomplete answers are never sent, so there is nothing to save.
  bool get canSave => reason != AttendanceReasons.quizIncomplete;

  static AttendanceCheck of({
    required AttendanceSession session,
    required GeoPosition position,
    List<int>? answers,
  }) {
    final meters = Geo.distanceMeters(
      position.latitude,
      position.longitude,
      session.latitude ?? double.nan,
      session.longitude ?? double.nan,
    );
    String? reason;
    if (session.isQuiz && answers?.length != AppConstants.quizQuestionCount) {
      reason = AttendanceReasons.quizIncomplete;
    } else if (position.isMocked) {
      reason = AttendanceReasons.mockLocation;
    } else if (!Geo.isWithinRadius(meters, session.radius)) {
      reason = AttendanceReasons.outOfRange;
    }
    return AttendanceCheck(distance: (meters * 10).roundToDouble() / 10, reason: reason);
  }
}
