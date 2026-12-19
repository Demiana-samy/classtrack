import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:classtrack/core/error/failures.dart';
import 'package:classtrack/features/attendance/domain/logic/class_report.dart';
import 'package:classtrack/features/attendance/domain/repositories/results_exporter.dart';

/// Phone: asks where to save the file. Browser: downloads it.
class ExcelResultsExporter implements ResultsExporter {
  static const _mimeType = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  @override
  Future<bool> saveExcel(ClassReport report, {required String className}) async {
    try {
      final uri = await FilePicker.saveFile(
        fileName: fileName(className),
        bytes: buildBytes(report),
        mimeType: _mimeType,
      );
      return kIsWeb || uri != null;
    } catch (e) {
      if (kDebugMode) debugPrint('Excel export failed: $e');
      throw const AppFailure('Could not save the Excel file. Try again.');
    }
  }

  /// Always the same name for a class, so a new export replaces the old file.
  /// Without characters that file systems refuse.
  static String fileName(String className) {
    final name = className.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ').trim();
    return '${name.isEmpty ? 'Class' : name} attendance.xlsx';
  }

  static final _green = ExcelColor.fromHexString('FF1E7B4F');
  static final _red = ExcelColor.fromHexString('FFC0392B');
  static final _orange = ExcelColor.fromHexString('FFB9770E');

  static ExcelColor? _color(Object? v) => switch (v) {
        final String s when s.startsWith('Present') || s == 'On track' => _green,
        'Absent' || 'At risk' => _red,
        final String s when s.startsWith('Rejected') || s == 'Keep an eye' => _orange,
        _ => null,
      };

  static Uint8List buildBytes(ClassReport report) {
    final excel = Excel.createExcel();
    excel.rename(excel.getDefaultSheet()!, 'Attendance');
    final sheet = excel['Attendance'];
    final table = report.toTable();
    const firstStatus = 6; // "Status", then one column per session
    for (final (y, row) in table.indexed) {
      sheet.appendRow([
        for (final v in row)
          switch (v) {
            null => null,
            final int n => IntCellValue(n),
            final double n => DoubleCellValue(n),
            _ => TextCellValue('$v'),
          },
      ]);
      for (final (c, v) in row.indexed) {
        final color = y > 0 && c >= firstStatus ? _color(v) : null;
        if (y > 0 && color == null) continue;
        sheet.cell(CellIndex.indexByColumnRow(columnIndex: c, rowIndex: y)).cellStyle =
            color == null ? CellStyle(bold: true) : CellStyle(fontColorHex: color);
      }
    }
    for (var c = 0; c < table.first.length; c++) {
      final longest = table.map((r) => '${r[c] ?? ''}'.length).reduce((a, b) => a > b ? a : b);
      sheet.setColumnWidth(c, longest + 4.0);
    }
    return Uint8List.fromList(excel.encode()!);
  }
}
