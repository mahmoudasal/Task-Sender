import '../../domain/entities/group.dart';
import '../../domain/entities/parsed_schedule.dart';
import 'schedule_grid_parser.dart';
import 'xlsx_sheet_reader.dart';

/// Parses .xlsx bytes into each instructor's regular groups.
///
/// * A worksheet whose cells name 2+ instructor blocks is read block by
///   block (names from the cells).
/// * Otherwise the worksheet is one instructor, named after its tab, and
///   only its first grid is used (the later one is compensation).
class ScheduleParser {
  final XlsxSheetReader _reader;
  final ScheduleGridParser _grid;

  const ScheduleParser({
    this._reader = const XlsxSheetReader(),
    this._grid = const ScheduleGridParser(),
  });

  /// Throws [FormatException] when the file is unreadable or has no
  /// recognisable schedule.
  ParsedSchedule parse(List<int> bytes) {
    final List<SheetGrid> sheets;
    try {
      sheets = _reader.read(bytes);
    } catch (e) {
      throw const FormatException('This file is not a readable .xlsx sheet.');
    }

    final result = <String, List<Group>>{};
    void add(String name, List<Group> groups) {
      final key = ParsedSchedule.normalizeName(name);
      if (name.isEmpty ||
          result.keys.any((n) => ParsedSchedule.normalizeName(n) == key)) {
        return;
      }
      result[name] = groups;
    }

    for (final sheet in sheets) {
      final blocks = _grid.parse(sheet.rows);
      if (blocks.groupsByInstructor.length >= 2) {
        blocks.groupsByInstructor.forEach(add);
        continue;
      }
      final groups = _grid.firstGrid(sheet.rows);
      if (groups != null) add(sheet.name, groups);
    }

    if (result.isEmpty) {
      throw const FormatException(
        'No schedule found. Each instructor needs a grid with a day-name '
        'header row (Friday … Thursday) and times on the left.',
      );
    }
    return ParsedSchedule(result);
  }
}
