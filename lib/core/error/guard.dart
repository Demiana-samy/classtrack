import 'package:cloud_functions/cloud_functions.dart';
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
  } on FirebaseFunctionsException catch (e) {
    if (kDebugMode) debugPrint('Cloud Function failed: ${e.code} ${e.message} ${e.details}');
    throw AppFailure(ErrorMessages.fromFunctions(e));
  } catch (e) {
    if (kDebugMode) debugPrint('Firebase call failed: $e');
    throw AppFailure(fallback);
  }
}
