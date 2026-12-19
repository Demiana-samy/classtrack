class AppConstants {
  static const sessionDurationSeconds = 120; // exactly 2 minutes
  static const quizQuestionCount = 5;
  static const defaultRadiusMeters = 50;
  static const minRadiusMeters = 10;
  static const maxRadiusMeters = 500;

  /// A student who misses more than this part of the sessions is "at risk".
  static const maxAbsencePercent = 25;

  /// Lecture files live in the free database (1 GB in total). Same limit in firestore.rules.
  static const maxFileMegabytes = 10;
}

/// Firestore collection names.
class Col {
  static const users = 'users';
  static const classes = 'classes';
  static const joinCodes = 'joinCodes';

  /// Under `classes/{id}`.
  static const materials = 'materials';
  static const enrollments = 'enrollments';
  static const sessions = 'attendance_sessions';
  static const records = 'attendance_records';
}

class Roles {
  static const teacher = 'teacher';
  static const student = 'student';
}

class Modes {
  static const punchIn = 'punch_in';
  static const quiz = 'quiz';
}
