import 'package:equatable/equatable.dart';

/// Outcome of one attempt. `firestore.rules` decide, the app only shows it.
class AttendanceResult extends Equatable {
  const AttendanceResult({
    required this.accepted,
    required this.status,
    this.reason,
    this.distance,
    this.radius,
  });

  AttendanceResult because(String reason) =>
      AttendanceResult(accepted: accepted, status: status, reason: reason);

  final bool accepted;
  final String status; // present | rejected
  final String? reason; // see AttendanceReasons
  final double? distance;
  final num? radius;

  @override
  List<Object?> get props => [accepted, status, reason, distance, radius];
}
