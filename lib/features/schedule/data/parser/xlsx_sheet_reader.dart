import 'package:excel/excel.dart';

import '../../../../core/utils/clock_time.dart';

/// A worksheet's tab name and its cells as text.
typedef SheetGrid = ({String name, List<List<String>> rows});

/// Decodes an .xlsx into plain string grids (one per worksheet) so the
/// layout parser does not depend on the excel package.
class XlsxSheetReader {
  const XlsxSheetReader();

  /// Throws if [bytes] is not a readable .xlsx file.
  List<SheetGrid> read(List<int> bytes) {
    final excel = Excel.decodeBytes(bytes);
    return [
      for (final MapEntry(key: name, value: sheet) in excel.tables.entries)
        (
          name: name.trim(),
          rows: [
            for (final row in sheet.rows)
              [for (final cell in row) cellText(cell?.value)],
          ],
        ),
    ];
  }

  static String cellText(CellValue? value) {
    return switch (value) {
      null => '',
      TextCellValue() => value.value.toString().trim(),
      TimeCellValue(:final hour, :final minute) => ClockTime(
        hour,
        minute,
      ).label,
      DateTimeCellValue(:final year, :final hour, :final minute) =>
        year <= 1900
            ? ClockTime(hour, minute).label
            : value.asDateTimeLocal().toIso8601String(),
      DoubleCellValue(value: final v) =>
        ClockTime.fromDayFraction(v)?.label ?? _number(v),
      IntCellValue(value: final v) => v.toString(),
      DateCellValue() => value.asDateTimeLocal().toIso8601String(),
      BoolCellValue(value: final v) => v.toString(),
      FormulaCellValue() => '',
    };
  }

  static String _number(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}
