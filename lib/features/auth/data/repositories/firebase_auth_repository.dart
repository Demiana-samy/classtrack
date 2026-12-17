import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:classtrack/core/constants/app_constants.dart';
import 'package:classtrack/core/error/error_messages.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/auth/data/models/app_user_model.dart';
import 'package:classtrack/features/auth/domain/entities/app_user.dart';
import 'package:classtrack/features/auth/domain/repositories/auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  @override
  Future<AppUser?> fetchCurrentUser() async {
    final u = _auth.currentUser;
    if (u == null) return null;
    try {
      final doc = await _db.collection(Col.users).doc(u.uid).get();
      if (!doc.exists) return null;
      return AppUserModel.fromMap(doc.id, doc.data()!);
    } catch (e) {
      throw AppFailure(ErrorMessages.authStart(e));
    }
  }

  @override
  Future<AppUser> signIn(String email, String password) => _guard(() async {
        await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        final user = await fetchCurrentUser();
        if (user == null) throw const AppFailure('Your profile was not found. Register again.');
        return user;
      });

  @override
  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    required String role,
    String? studentId,
  }) =>
      _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
        final user = AppUser(
          id: cred.user!.uid,
          name: name.trim(),
          email: email.trim(),
          role: role,
          studentId: role == Roles.student ? studentId?.trim() : null,
        );
        await _db.collection(Col.users).doc(user.id).set(AppUserModel.toMap(user));
        return user;
      });

  @override
  Future<void> signOut() => _auth.signOut();

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw AppFailure(ErrorMessages.fromAuth(e));
    } catch (_) {
      throw const AppFailure(ErrorMessages.generic);
    }
  }
}
