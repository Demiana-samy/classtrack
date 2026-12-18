import 'package:cloud_functions/cloud_functions.dart';
import 'package:classtrack/core/backend/backend_api.dart';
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
    throw AppFailure(ErrorMessages.fromFunctions(e));
  } on BackendException catch (e) {
    throw AppFailure(ErrorMessages.fromServer(e.code, e.message));
  } catch (_) {
    throw AppFailure(fallback);
  }
}
