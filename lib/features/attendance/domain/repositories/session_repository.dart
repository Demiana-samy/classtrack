import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/entities/attendance_session.dart';
import 'package:classtrack/features/attendance/domain/entities/geo_position.dart';
import 'package:classtrack/features/quiz/domain/entities/quiz_question.dart';

/// Contract for attendance sessions (FR3, FR5). Implemented by `FirebaseSessionRepository`.
/// Futures throw [AppFailure].
abstract interface class SessionRepository {
  /// Teacher opens a 2-minute session at [center]. The server sets the times.
  /// Returns the new session id.
  Future<String> startSession({
    required String classId,
    required String mode,
    required GeoPosition center,
    required int radius,
    List<QuizQuestion>? questions,
  });

  /// One session, live. Emits null when it does not exist.
  Stream<AttendanceSession?> watchSession(String sessionId);

  Future<AttendanceSession?> fetchSession(String sessionId);

  /// Active sessions of these classes, live (Student Home).
  Stream<List<AttendanceSession>> watchActiveSessions(List<String> classIds);

  /// Sessions of one class, newest first, live (Class Details).
  Stream<List<AttendanceSession>> watchClassSessions(String classId);

  /// Latest sessions of one class, newest first (Attendance History).
  Future<List<AttendanceSession>> fetchSessionHistory(String classId);

  /// Quiz questions WITHOUT the answers (`correctIndex` is -1).
  Future<List<QuizQuestion>> fetchQuizQuestions(String sessionId);

  /// Teacher ends the session early.
  Future<void> closeSession(String sessionId);
}
