import 'package:equatable/equatable.dart';

/// Answer of the `submitAttendance` Cloud Function. The server decides, the app only shows it.
class AttendanceResult extends Equatable {
  const AttendanceResult({
    required this.accepted,
    required this.status,
    this.reason,
    this.distance,
    this.radius,
    this.quizScore,
  });

  final bool accepted;
  final String status; // present | rejected
  final String? reason; // see AttendanceReasons
  final double? distance;
  final num? radius;
  final int? quizScore;

  @override
  List<Object?> get props => [accepted, status, reason, distance, radius, quizScore];
}
