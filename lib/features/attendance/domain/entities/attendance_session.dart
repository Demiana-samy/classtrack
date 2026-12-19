import 'package:equatable/equatable.dart';
import 'package:classtrack/core/constants/app_constants.dart';

/// One document from `attendance_sessions` (written by the teacher, checked by firestore.rules).
class AttendanceSession extends Equatable {
  const AttendanceSession({
    required this.id,
    required this.classId,
    required this.mode,
    required this.radius,
    required this.startTime,
    required this.expiryTime,
    required this.status,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String classId;
  final String mode; // Modes.punchIn | Modes.quiz
  final int radius;
  final DateTime startTime;
  final DateTime expiryTime;
  final String status; // 'active' | 'closed'

  /// Teacher's position when the session started (centre of the allowed circle).
  final double? latitude;
  final double? longitude;

  bool get isQuiz => mode == Modes.quiz;

  /// Active means the server says active AND the expiry time has not passed.
  bool isOpenAt(DateTime now) => status == 'active' && now.isBefore(expiryTime);

  AttendanceSession closed() => AttendanceSession(
        id: id,
        classId: classId,
        mode: mode,
        radius: radius,
        startTime: startTime,
        expiryTime: expiryTime,
        status: 'closed',
        latitude: latitude,
        longitude: longitude,
      );

  Duration remainingAt(DateTime now) {
    final left = expiryTime.difference(now);
    return left.isNegative ? Duration.zero : left;
  }

  @override
  List<Object?> get props =>
      [id, classId, mode, radius, startTime, expiryTime, status, latitude, longitude];
}
