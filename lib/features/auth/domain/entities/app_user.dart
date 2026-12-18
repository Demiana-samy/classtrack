import 'package:equatable/equatable.dart';
import 'package:classtrack/core/constants/app_constants.dart';

class AppUser extends Equatable {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.studentId,
  });

  final String id;
  final String name;
  final String email;
  final String role; // 'teacher' | 'student'
  final String? studentId;

  bool get isTeacher => role == Roles.teacher;

  @override
  List<Object?> get props => [id, name, email, role, studentId];
}
