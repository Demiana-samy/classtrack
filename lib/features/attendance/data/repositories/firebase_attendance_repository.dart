import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/attendance/data/models/attendance_mappers.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';

class FirebaseAttendanceRepository implements AttendanceRepository {
  FirebaseAttendanceRepository(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _records => _db.collection(Col.records);

  /// All checks run in the `submitAttendance` Cloud Function (FR7).
  @override
  Future<AttendanceResult> submit({
    required String sessionId,
    required GeoPosition position,
    List<int>? answers,
  }) =>
      guardFirebase(() async {
        final res = await _functions.httpsCallable('submitAttendance').call({
          'sessionId': sessionId,
          'latitude': position.latitude,
          'longitude': position.longitude,
          'accuracy': position.accuracy,
          'isMocked': position.isMocked,
          if (answers != null) 'answers': answers,
        });
        return AttendanceResultModel.fromMap(res.data as Map);
      });

  /// The `teacherID` filter is required: rules only allow the teacher's own records.
  Query<Map<String, dynamic>> _ofSession(String sessionId, String teacherId) =>
      _records.where('sessionID', isEqualTo: sessionId).where('teacherID', isEqualTo: teacherId);

  @override
  Stream<List<AttendanceRecord>> watchSessionRecords(String sessionId,
          {required String teacherId}) =>
      _ofSession(sessionId, teacherId).snapshots().map(_toRecords);

  @override
  Future<List<AttendanceRecord>> fetchSessionRecords(String sessionId,
          {required String teacherId}) =>
      guardFirebase(() async => _toRecords(await _ofSession(sessionId, teacherId).get()));

  /// Rules allow `studentID == me` only.
  @override
  Future<List<AttendanceRecord>> fetchStudentRecords(String studentId) => guardFirebase(
        () async => _toRecords(await _records.where('studentID', isEqualTo: studentId).get()),
      );

  List<AttendanceRecord> _toRecords(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map((d) => AttendanceRecordModel.fromMap(d.data())).toList();
}
