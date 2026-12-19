import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:classtrack/core/error/error_messages.dart';
import 'package:classtrack/core/error/failures.dart';

/// Runs a Firebase call and turns any error into an [AppFailure].
/// Used by every Firebase repository so ViewModels only catch [AppFailure].
Future<T> guardFirebase<T>(
  Future<T> Function() action, {
  String fallback = ErrorMessages.generic,
}) async {
  try {
    return await action();
  } on AppFailure {
    rethrow;
  } on FirebaseException catch (e) {
    if (kDebugMode) debugPrint('Firebase call failed: ${e.code} ${e.message}');
    throw AppFailure(ErrorMessages.fromFirestore(e.code) ?? fallback);
  } catch (e) {
    if (kDebugMode) debugPrint('Firebase call failed: $e');
    throw AppFailure(fallback);
  }
}
