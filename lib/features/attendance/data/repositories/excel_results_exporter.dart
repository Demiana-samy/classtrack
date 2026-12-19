import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/logic/session_results.dart';
import 'package:classtrack/features/attendance/domain/repositories/results_exporter.dart';

/// Phone: asks where to save the file. Browser: downloads it.
class ExcelResultsExporter implements ResultsExporter {
  static const _mimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  @override
  Future<bool> saveExcel(SessionResults results, {required String className}) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: fileName(results, className),
        bytes: buildBytes(results, className),
        mimeType: _mimeType,
      );
      return kIsWeb || uri != null;
    } catch (e) {
      if (kDebugMode) debugPrint('Excel export failed: $e');
      throw const AppFailure('Could not save the Excel file. Try again.');
    }
  }

  /// `Mobile Programming 2026-12-19 10-30.xlsx`, without characters that file systems refuse.
  static String fileName(SessionResults results, String className) {
    final name = className.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ').trim();
    final date = DateFormat('yyyy-MM-dd HH-mm').format(results.session.startTime);
    return '${name.isEmpty ? 'Attendance' : name} $date.xlsx';
  }

  static Uint8List buildBytes(SessionResults results, String className) {
    final excel = Excel.createExcel();
    excel.rename(excel.getDefaultSheet()!, 'Attendance');
    final sheet = excel['Attendance'];
    final table = results.toTable(className: className);
    for (final row in table) {
      sheet.appendRow([
        for (final v in row)
          switch (v) {
            null => null,
            final int n => IntCellValue(n),
            _ => TextCellValue('$v'),
          },
      ]);
    }
    for (var c = 0; c < table.first.length; c++) {
      sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: 0)).cellStyle =
          CellStyle(bold: true);
      final longest = table.map((r) => '${r[c] ?? ''}'.length).reduce((a, b) => a > b ? a : b);
      sheet.setColumnWidth(c, longest + 4.0);
    }
    return Uint8List.fromList(excel.encode()!);
  }
}
