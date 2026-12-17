import 'package:equatable/equatable.dart';

/// Answer of the `joinClass` Cloud Function.
class JoinResult extends Equatable {
  const JoinResult({
    required this.classId,
    required this.className,
    required this.alreadyJoined,
  });

  final String classId;
  final String className;
  final bool alreadyJoined;

  @override
  List<Object?> get props => [classId, className, alreadyJoined];
}
