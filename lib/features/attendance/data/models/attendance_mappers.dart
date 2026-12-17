import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';

/// Firestore / Cloud Function maps -> domain entities.
/// Only the data layer knows field names such as `classID` or `Timestamp`.
class AttendanceSessionModel {
  const AttendanceSessionModel._();

  static AttendanceSession fromMap(String id, Map<String, dynamic> m) {
    DateTime time(Object? v) =>
        v is Timestamp ? v.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
    return AttendanceSession(
      id: id,
      classId: m['classID'] as String? ?? '',
      mode: m['mode'] as String? ?? Modes.punchIn,
      radius: (m['radius'] as num?)?.toInt() ?? AppConstants.defaultRadiusMeters,
      startTime: time(m['startTime']),
      expiryTime: time(m['expiryTime']),
      status: m['status'] as String? ?? 'closed',
      latitude: (m['latitude'] as num?)?.toDouble(),
      longitude: (m['longitude'] as num?)?.toDouble(),
    );
  }
}

class AttendanceRecordModel {
  const AttendanceRecordModel._();

  static AttendanceRecord fromMap(Map<String, dynamic> m) => AttendanceRecord(
        sessionId: m['sessionID'] as String? ?? '',
        studentId: m['studentID'] as String? ?? '',
        classId: m['classID'] as String? ?? '',
        status: m['status'] as String? ?? 'rejected',
        timestamp: (m['timestamp'] as Timestamp?)?.toDate(),
        distance: (m['distance'] as num?)?.toDouble(),
        quizScore: (m['quizScore'] as num?)?.toInt(),
        quizSubmitted: m['quizSubmitted'] == true,
      );
}

class AttendanceResultModel {
  const AttendanceResultModel._();

  static AttendanceResult fromMap(Map<dynamic, dynamic> m) => AttendanceResult(
        accepted: m['accepted'] as bool,
        status: m['status'] as String,
        reason: m['reason'] as String?,
        distance: (m['distance'] as num?)?.toDouble(),
        radius: m['radius'] as num?,
        quizScore: (m['quizScore'] as num?)?.toInt(),
      );
}
