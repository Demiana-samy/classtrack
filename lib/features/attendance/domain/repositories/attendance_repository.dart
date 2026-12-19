import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';

/// Contract for attendance records (FR4, FR6, FR8). Implemented by
/// `FirebaseAttendanceRepository`. Futures throw [AppFailure].
abstract interface class AttendanceRepository {
  /// The ONLY way to create a record. `firestore.rules` check time, enrollment,
  /// distance and "one record per student" (FR7). [answers] only in quiz mode.
  Future<AttendanceResult> submit({
    required String sessionId,
    required GeoPosition position,
    List<int>? answers,
  });

  /// Records of one session, live (teacher dashboard).
  Stream<List<AttendanceRecord>> watchSessionRecords(String sessionId, {required String teacherId});

  Future<List<AttendanceRecord>> fetchSessionRecords(String sessionId, {required String teacherId});

  /// Records of all sessions of one class (teacher).
  Future<List<AttendanceRecord>> fetchClassRecords(String classId, {required String teacherId});

  /// The student's own records.
  Future<List<AttendanceRecord>> fetchStudentRecords(String studentId);
}
