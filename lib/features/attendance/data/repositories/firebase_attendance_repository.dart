import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/attendance/data/models/attendance_mappers.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_reasons.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_record.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_result.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/logic/attendance_check.dart';
import 'package:classtrack/features/attendance/domain/repositories/attendance_repository.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

class FirebaseAttendanceRepository implements AttendanceRepository {
  FirebaseAttendanceRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _records => _db.collection(Col.records);

  static const _refused = AttendanceResult(accepted: false, status: 'rejected');

  /// The app looks for the reason of a rejection, to show a clear message. The
  /// real decision is in `firestore.rules`: server time, enrollment, distance
  /// and one record per student are checked again when the record is written.
  @override
  Future<AttendanceResult> submit({
    required String sessionId,
    required GeoPosition position,
    List<int>? answers,
  }) =>
      guardFirebase(() async {
        final uid = _auth.currentUser!.uid;
        final doc = await _db.collection(Col.sessions).doc(sessionId).get();
        if (!doc.exists) return _refused.because(AttendanceReasons.sessionNotFound);
        final session = AttendanceSessionModel.fromMap(doc.id, doc.data()!);
        if (session.status != 'active') {
          return _refused.because(AttendanceReasons.sessionExpired);
        }
        final enrollment =
            await _db.collection(Col.enrollments).doc('${session.classId}_$uid').get();
        if (!enrollment.exists) return _refused.because(AttendanceReasons.notEnrolled);

        final check = AttendanceCheck.of(session: session, position: position, answers: answers);
        if (!check.canSave) return _refused.because(check.reason!);

        try {
          // A transaction needs the server, so an attempt is never queued offline.
          return await _db.runTransaction((tx) async {
            final ref = _records.doc('${sessionId}_$uid');
            final old = await tx.get(ref);
            if (old.data()?['status'] == 'present') {
              return _refused.because(AttendanceReasons.alreadyAttended);
            }
            tx.set(ref, {
              'sessionID': sessionId,
              'studentID': uid,
              'classID': session.classId,
              'teacherID': doc.data()!['teacherID'],
              'timestamp': FieldValue.serverTimestamp(),
              'latitude': position.latitude,
              'longitude': position.longitude,
              'distance': check.distance,
              'status': check.present ? 'present' : 'rejected',
              'locationVerified': check.present,
              'mockLocation': position.isMocked,
              'quizSubmitted': session.isQuiz,
              if (session.isQuiz) 'answers': answers,
            });
            return AttendanceResult(
              accepted: check.present,
              status: check.present ? 'present' : 'rejected',
              reason: check.reason,
              distance: check.distance,
              radius: session.radius,
            );
          });
        } on FirebaseException catch (e) {
          if (e.code != 'permission-denied') rethrow;
          // Everything else was checked above: the 2 minutes are over, or the
          // student stands exactly on the edge of the radius.
          return _refused.because(session.isOpenAt(DateTime.now())
              ? AttendanceReasons.outOfRange
              : AttendanceReasons.sessionExpired);
        }
      });

  /// The `teacherID` filter is required: rules only allow the teacher's own records.
  Query<Map<String, dynamic>> _ofSession(String sessionId, String teacherId) =>
      _records.where('sessionID', isEqualTo: sessionId).where('teacherID', isEqualTo: teacherId);

  @override
  Stream<List<AttendanceRecord>> watchSessionRecords(String sessionId,
          {required String teacherId}) =>
      _ofSession(sessionId, teacherId).snapshots().asyncMap(_toRecords);

  @override
  Future<List<AttendanceRecord>> fetchSessionRecords(String sessionId,
          {required String teacherId}) =>
      guardFirebase(() async {
        final q = await _ofSession(sessionId, teacherId).get();
        final records = await _toRecords(q);
        await _storeScores(q, records);
        return records;
      });

  @override
  Future<List<AttendanceRecord>> fetchClassRecords(String classId, {required String teacherId}) =>
      guardFirebase(() async {
        final q = await _records
            .where('classID', isEqualTo: classId)
            .where('teacherID', isEqualTo: teacherId)
            .get();
        return _toRecords(q);
      });

  /// Saves `quizScore` in the records the first time the teacher opens the
  /// results. Rules refuse it while the session is open; then it is saved next time.
  Future<void> _storeScores(
      QuerySnapshot<Map<String, dynamic>> q, List<AttendanceRecord> records) async {
    try {
      // One write per record: rules allow only 20 lookups in one batch.
      await Future.wait([
        for (final (i, r) in records.indexed)
          if (r.quizScore != null && q.docs[i].data()['quizScore'] == null)
            q.docs[i].reference.update({'quizScore': r.quizScore}),
      ]).timeout(const Duration(seconds: 5));
    } catch (_) {
      // The results screen still shows the calculated score.
    }
  }

  /// Rules allow `studentID == me` only.
  @override
  Future<List<AttendanceRecord>> fetchStudentRecords(String studentId) => guardFirebase(
        () async => _toRecords(await _records.where('studentID', isEqualTo: studentId).get()),
      );

  Future<List<AttendanceRecord>> _toRecords(QuerySnapshot<Map<String, dynamic>> q) =>
      Future.wait(q.docs.map((d) async {
        final m = d.data();
        final answers = m['answers'] as List?;
        if (m['quizScore'] != null || answers == null) return AttendanceRecordModel.fromMap(m);
        final key = await _answerKey(m['sessionID'] as String);
        return AttendanceRecordModel.fromMap({
          ...m,
          if (key != null) 'quizScore': QuizScorer.countCorrect(key, List<int>.from(answers)),
        });
      }));

  final _answerKeys = <String, Future<List<int>?>>{};

  /// Correct options of a session. The teacher can always read them; a student
  /// only after the session is over (null before that: "no score yet").
  Future<List<int>?> _answerKey(String sessionId) => _answerKeys[sessionId] ??= () async {
        try {
          final doc = await _db.doc('${Col.sessions}/$sessionId/private/answers').get();
          return List<int>.from(doc.data()?['correct'] as List);
        } catch (_) {
          _answerKeys.remove(sessionId)?.ignore();
          return null;
        }
      }();
}
