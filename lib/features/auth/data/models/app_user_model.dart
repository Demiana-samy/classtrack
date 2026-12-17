import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';

/// `users/{uid}` document <-> [AppUser].
class AppUserModel {
  const AppUserModel._();

  static AppUser fromMap(String id, Map<String, dynamic> m) => AppUser(
        id: id,
        name: m['name'] as String? ?? '',
        email: m['email'] as String? ?? '',
        role: m['role'] as String? ?? Roles.student,
        studentId: m['studentID'] as String?,
      );

  static Map<String, dynamic> toMap(AppUser u) => {
        'name': u.name,
        'email': u.email,
        'role': u.role,
        if (u.studentId != null) 'studentID': u.studentId,
      };
}
