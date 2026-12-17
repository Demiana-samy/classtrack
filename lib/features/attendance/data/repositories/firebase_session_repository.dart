import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/quiz/data/models/quiz_question_model.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';

class SessionRepository {
  SessionRepository(this._db, this._functions);
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Future<String> startSession({
    required String classId,
    required String mode, 
    required double latitude,
    required double longitude,
    required int radius,
    List<QuizQuestionDraft>? questions,
  }) async {
    final res = await _functions.httpsCallable('startSession').call({
      'classId': classId,
      'mode': mode,
      'latitude': latitude,
      'longitude': longitude,
      'radius': radius,
      if (questions != null) 'questions': questions.map((q) => q.toMap()).toList(),
    });
    return (res.data as Map)['sessionId'] as String;
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchSession(String sessionId) =>
      _db.collection(Col.sessions).doc(sessionId).snapshots();

  /// Same as [watchSession] but mapped to a model. Emits null if the session does not exist.
  Stream<AttendanceSession?> watchSessionModel(String sessionId) =>
      watchSession(sessionId).map(
        (doc) => doc.exists ? AttendanceSession.fromMap(doc.id, doc.data()!) : null,
      );

  /// Quiz questions for students. They never contain the correct answer, so
  /// `correctIndex` is -1 here; the score is calculated by submitAttendance.
  Future<List<QuizQuestionDraft>> fetchQuizQuestions(String sessionId) async {
    final raw = await fetchQuestions(sessionId);
    return raw
        .map(
          (m) => QuizQuestionDraft(
            text: m['text'] as String? ?? '',
            options: List<String>.from(m['options'] as List? ?? const []),
            correctIndex: -1,
          ),
        )
        .toList();
  }

  /// Firestore `whereIn` throws on an empty list, so with no classes this stream
  /// emits nothing: show the "join a class" empty state for that case.
  Stream<QuerySnapshot<Map<String, dynamic>>> watchActiveSessions(List<String> classIds) =>
      classIds.isEmpty
          ? const Stream.empty()
          : _db
          .collection(Col.sessions)
          .where('classID', whereIn: classIds.take(30).toList())
          .where('status', isEqualTo: 'active')
          .snapshots();

  /// Active sessions of these classes as models (empty list when there are no classes).
  Stream<List<AttendanceSession>> watchActiveSessionModels(List<String> classIds) =>
      classIds.isEmpty
          ? Stream.value(const <AttendanceSession>[])
          : watchActiveSessions(classIds).map(
              (q) => q.docs.map((d) => AttendanceSession.fromMap(d.id, d.data())).toList(),
            );

  Future<AttendanceSession?> fetchSession(String sessionId) async {
    final doc = await _db.collection(Col.sessions).doc(sessionId).get();
    return doc.exists ? AttendanceSession.fromMap(doc.id, doc.data()!) : null;
  }

  /// Teacher ends a session early. firestore.rules allow only `status: closed`.
  Future<void> closeSession(String sessionId) =>
      _db.collection(Col.sessions).doc(sessionId).update({'status': 'closed'});

  /// Sessions of one class, newest first, live (Class Details "Sessions" tab).
  Stream<List<AttendanceSession>> watchClassSessions(String classId, {int limit = 30}) => _db
      .collection(Col.sessions)
      .where('classID', isEqualTo: classId)
      .orderBy('startTime', descending: true)
      .limit(limit)
      .snapshots()
      .map((q) => q.docs.map((d) => AttendanceSession.fromMap(d.id, d.data())).toList());

  /// Latest sessions of one class, newest first (uses the classID + startTime index).
  Future<List<AttendanceSession>> fetchSessionHistory(String classId, {int limit = 30}) async {
    final q = await _db
        .collection(Col.sessions)
        .where('classID', isEqualTo: classId)
        .orderBy('startTime', descending: true)
        .limit(limit)
        .get();
    return q.docs.map((d) => AttendanceSession.fromMap(d.id, d.data())).toList();
  }

  Future<List<Map<String, dynamic>>> fetchQuestions(String sessionId) async {
    final q = await _db
        .collection(Col.sessions)
        .doc(sessionId)
        .collection('questions')
        .orderBy('order')
        .get();
    return q.docs.map((d) => d.data()).toList();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchSessionHistory(String classId) => _db
      .collection(Col.sessions)
      .where('classID', isEqualTo: classId)
      .orderBy('startTime', descending: true)
      .snapshots();
}
