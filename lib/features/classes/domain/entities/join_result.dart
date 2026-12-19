import 'package:equatable/equatable.dart';

/// Outcome of joining a class with a code.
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
