import 'package:equatable/equatable.dart';

/// One document from `attendance_records` (written by the student, checked by firestore.rules).
class AttendanceRecord extends Equatable {
  const AttendanceRecord({
    required this.sessionId,
    required this.studentId,
    required this.classId,
    required this.status,
    this.timestamp,
    this.distance,
    this.quizScore,
    this.quizSubmitted = false,
  });

  final String sessionId;
  final String studentId;
  final String classId;
  final String status; // present | rejected | absent
  final DateTime? timestamp;
  final double? distance;
  final int? quizScore;
  final bool quizSubmitted;

  @override
  List<Object?> get props =>
      [sessionId, studentId, classId, status, timestamp, distance, quizScore, quizSubmitted];
}
