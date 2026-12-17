import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';

/// Contract for sign-in / sign-up. Implemented by `FirebaseAuthRepository`.
/// Every method throws [AppFailure] on error.
abstract interface class AuthRepository {
  /// The signed-in user with their `users` profile, or null when signed out.
  Future<AppUser?> fetchCurrentUser();

  Future<AppUser> signIn(String email, String password);

  /// Creates the Auth account and the `users/{uid}` doc with the role (FR1).
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? studentId,
  });

  Future<void> signOut();
}
