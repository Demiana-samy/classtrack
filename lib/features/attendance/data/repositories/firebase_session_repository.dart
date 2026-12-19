import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/core/error/guard.dart';
import 'package:classtrack/features/attendance/data/models/attendance_mappers.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/attendance/domain/repositories/session_repository.dart';
import 'package:classtrack/features/quiz/data/models/quiz_question_model.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

class FirebaseSessionRepository implements SessionRepository {
  FirebaseSessionRepository(this._db, this._auth);

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _sessions => _db.collection(Col.sessions);

  /// The session, its questions and the answer key are one write. `startTime`
  /// is the server clock; rules refuse any other value.
  @override
  Future<String> startSession({
    required String classId,
    required String mode,
    required GeoPosition center,
    required int radius,
    List<QuizQuestion>? questions,
  }) =>
      guardFirebase(() async {
        final now = DateTime.now();
        for (final old in await fetchSessionHistory(classId)) {
          if (old.isOpenAt(now)) {
            throw const AppFailure('A session is already running for this class.');
          }
          // Time ran out while the teacher's app was closed: tidy up its status.
          if (old.status == 'active') await closeSession(old.id);
        }

        final ref = _sessions.doc();
        // A transaction needs the server, so a session never starts offline.
        await _db.runTransaction((tx) async {
          tx.set(ref, {
            'classID': classId,
            'teacherID': _auth.currentUser!.uid,
            'mode': mode,
            'latitude': center.latitude,
            'longitude': center.longitude,
            'radius': radius,
            'startTime': FieldValue.serverTimestamp(),
            'status': 'active',
          });
          if (questions == null) return;
          for (var i = 0; i < questions.length; i++) {
            tx.set(ref.collection('questions').doc('$i'),
                QuizQuestionModel.toStudentMap(i, questions[i]));
          }
          tx.set(ref.collection('private').doc('answers'), {
            'correct': questions.map((q) => q.correctIndex).toList(),
          });
        });
        await _saveExpiry(ref);
        return ref.id;
      });

  /// Stores `expiryTime` (assignment schema) from the server's start time.
  /// If this fails the session still ends on time: rules and app use startTime.
  Future<void> _saveExpiry(DocumentReference<Map<String, dynamic>> ref) async {
    try {
      final start = (await ref.get()).data()!['startTime'] as Timestamp;
      await ref.update({
        'expiryTime':
            Timestamp(start.seconds + AppConstants.sessionDurationSeconds, start.nanoseconds),
      }).timeout(const Duration(seconds: 5));
    } catch (_) {}
  }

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
      .limit(200); // more than one semester

  List<AttendanceSession> _toSessions(QuerySnapshot<Map<String, dynamic>> q) =>
      q.docs.map((d) => AttendanceSessionModel.fromMap(d.id, d.data())).toList();

  /// `questions/{0..4}` never contain the answer, so a student cannot find it there.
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
