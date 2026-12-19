import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/logic/session_results.dart';

/// Saves the results table as a file. Throws [AppFailure].
abstract interface class ResultsExporter {
  /// False when the teacher closed the "save" window without saving.
  Future<bool> saveExcel(SessionResults results, {required String className});
}
