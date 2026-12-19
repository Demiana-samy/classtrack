import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';

/// Saves the attendance of a whole class as one file. Throws [AppFailure].
abstract interface class ResultsExporter {
  /// False when the teacher closed the "save" window without saving.
  Future<bool> saveExcel(ClassReport report, {required String className});
}
