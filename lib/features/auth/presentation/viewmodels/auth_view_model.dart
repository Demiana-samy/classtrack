import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';

enum AuthStatus { unknown, authenticated, unauthenticated, failed }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isBusy = false,
    this.error,
  });

  final AuthStatus status;
  final AppUser? user;
  final bool isBusy;
  final String? error;

  @override
  List<Object?> get props => [status, user, isBusy, error];
}

/// ViewModel for Splash / Login / Register / Profile (FR1).
/// Holds the signed-in [AppUser]; the router opens the home screen of its role.
class AuthViewModel extends Cubit<AuthState> {
  AuthViewModel(this._repo, {AuthState initial = const AuthState()}) : super(initial);

  final AuthRepository _repo;

  Future<void> start() async {
    try {
      final user = await _repo.fetchCurrentUser();
      emit(
        user == null
            ? const AuthState(status: AuthStatus.unauthenticated)
            : AuthState(status: AuthStatus.authenticated, user: user),
      );
    } on AppFailure catch (e) {
      emit(AuthState(status: AuthStatus.failed, error: e.message));
    }
  }

  Future<void> login(String email, String password) => _run(() => _repo.signIn(email, password));

  Future<void> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? studentId,
  }) =>
      _run(
        () => _repo.register(
          name: name,
          email: email,
          password: password,
          role: role,
          studentId: studentId,
        ),
      );

  Future<void> logout() async {
    await _repo.signOut();
    emit(const AuthState(status: AuthStatus.unauthenticated));
  }

  Future<void> _run(Future<AppUser> Function() action) async {
    emit(AuthState(status: state.status, user: state.user, isBusy: true));
    try {
      final user = await action();
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on AppFailure catch (e) {
      emit(AuthState(status: AuthStatus.unauthenticated, error: e.message));
    }
  }
}
