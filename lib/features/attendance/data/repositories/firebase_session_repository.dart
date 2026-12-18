import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/attendance/data/models/attendance_mappers.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/quiz/data/models/quiz_question_model.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

class FirebaseSessionRepository implements SessionRepository {
  FirebaseSessionRepository(this._db, this._functions);

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  CollectionReference<Map<String, dynamic>> get _sessions => _db.collection(Col.sessions);

  /// Calls the `startSession` Cloud Function: start/expiry times come from the server clock.
  @override
  Future<String> startSession({
    required String classId,
    required String mode,
    required GeoPosition center,
    required int radius,
    List<QuizQuestion>? questions,
  }) =>
      guardFirebase(() async {
        final res = await _functions.httpsCallable('startSession').call({
          'classId': classId,
          'mode': mode,
          'latitude': center.latitude,
          'longitude': center.longitude,
          'radius': radius,
          if (questions != null) 'questions': questions.map(QuizQuestionModel.toMap).toList(),
        });
        return (res.data as Map)['sessionId'] as String;
      });

  @override
  Stream<AttendanceSession?> watchSession(String sessionId) => _sessions
      .doc(sessionId)
      .snapshots()
      .map((doc) => doc.exists ? AttendanceSessionModel.fromMap(doc.id, doc.data()!) : null);

  @override
  Future<AttendanceSession?> fetchSession(String sessionId) => guardFirebase(() async {
        final doc = await _sessions.doc(sessionId).get();
        return doc.exists ? AttendanceSessionModel.fromMap(doc.id, doc.data()!) : null;
      });

  /// Firestore `whereIn` throws on an empty list, so no classes = empty list.
  @override
  Stream<List<AttendanceSession>> watchActiveSessions(List<String> classIds) => classIds.isEmpty
      ? Stream.value(const <AttendanceSession>[])
      : _sessions
          .where('classID', whereIn: classIds.take(30).toList())
          .where('status', isEqualTo: 'active')
          .snapshots()
          .map(_toSessions);

  @override
  Stream<List<AttendanceSession>> watchClassSessions(String classId) =>
      _classSessions(classId).snapshots().map(_toSessions);

  @override
  Future<List<AttendanceSession>> fetchSessionHistory(String classId) =>
      guardFirebase(() async => _toSessions(await _classSessions(classId).get()));

  /// Uses the `classID + startTime` index (firestore.indexes.json).
  Query<Map<String, dynamic>> _classSessions(String classId) => _sessions
      .where('classID', isEqualTo: classId)
      .orderBy('startTime', descending: true)
      .limit(30);

  List<AttendanceSession> _toSessions(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map((d) => AttendanceSessionModel.fromMap(d.id, d.data())).toList();

  /// `questions/{0..4}` never contain the answer; the score is computed by the server.
  @override
  Future<List<QuizQuestion>> fetchQuizQuestions(String sessionId) => guardFirebase(() async {
        final q = await _sessions.doc(sessionId).collection('questions').orderBy('order').get();
        return q.docs.map((d) => QuizQuestionModel.fromStudentMap(d.data())).toList();
      }, fallback: 'Could not load the quiz. Check your connection.');

  /// firestore.rules allow the owning teacher to change only `status` to `closed`.
  @override
  Future<void> closeSession(String sessionId) => guardFirebase(
        () => _sessions.doc(sessionId).update({'status': 'closed'}),
        fallback: 'Could not end the session. Try again.',
      );
}
