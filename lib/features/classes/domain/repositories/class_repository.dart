import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/classes/domain/entities/class_info.dart';
import 'package:classtrack/features/classes/domain/entities/join_result.dart';
import 'package:classtrack/features/classes/domain/entities/student_info.dart';

/// Contract for classes and enrollments (FR2). Implemented by `FirebaseClassRepository`.
/// Futures throw [AppFailure]; streams emit an error the ViewModel turns into a message.
abstract interface class ClassRepository {
  /// Teacher creates a class with a join code. Returns the new class id.
  Future<String> createClass({
    required String name,
    required String semester,
    required String teacherId,
    required String joinCode,
  });

  /// My classes as a teacher, live, sorted by name.
  Stream<List<ClassInfo>> watchTeacherClasses(String teacherId);

  Future<int> fetchStudentCount(String classId);

  /// Roster of a class, live.
  Stream<List<StudentInfo>> watchClassStudents(String classId);

  Future<List<StudentInfo>> fetchClassStudents(String classId);

  /// Null if the class is missing or not readable.
  Future<ClassInfo?> fetchClassInfo(String classId);

  /// Student joins with a code; the server checks it (`joinClass` function).
  Future<JoinResult> joinByCode(String code);

  /// IDs of the classes the student is enrolled in, live.
  Stream<List<String>> watchStudentClassIds(String studentId);

  /// classId -> when the student joined.
  Future<Map<String, DateTime?>> fetchStudentJoinDates(String studentId);
}
