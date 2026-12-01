import '../../../../core/utils/clock_time.dart';
import '../../../../core/utils/course_name.dart';
import '../../../../core/utils/schedule_day.dart';
import '../../domain/entities/group.dart';
import '../../domain/entities/parsed_schedule.dart';

/// Parses the schedule worksheet once it has been flattened to strings.
///
/// Two workbook layouts are supported (see README):
/// * one worksheet per instructor, named after them → [firstGrid];
/// * one worksheet with several name-headed blocks → [parse].
///
/// Layout rules:
/// * A header row is any row with at least [_minDaysInHeader] day names;
///   its columns give the day of each grid column (no hardcoded columns).
/// * Every header starts a grid. The time of a grid row is the right-most
///   time-like cell to the left of the first day column.
/// * The instructor of a grid is a name-like cell on the header row or in
///   the rows between the previous grid and this header (nearest wins).
///   A grid with no new name above it belongs to the previous instructor
///   and is their compensation grid → ignored. Only each instructor's
///   first grid is used.
class ScheduleGridParser {
  const ScheduleGridParser();

  static const _minDaysInHeader = 4;

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);
  static final RegExp _digit = RegExp(r'\d');
  static final RegExp _compensation = RegExp(
    r'compensation|compensat|تعويض',
    caseSensitive: false,
  );
  static final RegExp _ignoredCell = RegExp(
    r'^(?:day\s*-?\s*off|off|free|holiday|n/?a|x+|-+|\.+|ـ+)$',
    caseSensitive: false,
  );
  static final RegExp _nonNameWord = RegExp(
    r'^(?:time|times|day|days|الوقت|الميعاد|schedule|total|break|name|instructor|regular|notes?|day\s*off)$',
    caseSensitive: false,
  );

  /// Groups of the first (regular) grid on a sheet, or `null` when the
  /// sheet has no day-header row. Used when one worksheet = one instructor.
  List<Group>? firstGrid(List<List<String>> rows) {
    final headers = _headers(rows);
    if (headers.isEmpty) return null;
    final headerRows = headers.keys.toList()..sort();
    final first = headerRows.first;
    final nextHeader = headerRows.length > 1 ? headerRows[1] : rows.length;
    final dayColumns = headers[first]!;
    final dataEnd = _dataEnd(rows, first, nextHeader, dayColumns);
    return _readGrid(rows, first, dataEnd, dayColumns);
  }

  /// Parses a sheet holding several instructor blocks, each introduced by
  /// a name row.
  ParsedSchedule parse(List<List<String>> rows) {
    final headers = _headers(rows);
    final headerRows = headers.keys.toList()..sort();

    final result = <String, List<Group>>{};
    String? currentInstructor;
    var gapStart = 0;

    for (var k = 0; k < headerRows.length; k++) {
      final headerRow = headerRows[k];
      final dayColumns = headers[headerRow]!;
      final nextHeader = k + 1 < headerRows.length
          ? headerRows[k + 1]
          : rows.length;
      final dataEnd = _dataEnd(rows, headerRow, nextHeader, dayColumns);

      final name = _findInstructor(rows, gapStart, headerRow, dayColumns);
      final isNewBlock =
          name != null &&
          (currentInstructor == null ||
              ParsedSchedule.normalizeName(name) !=
                  ParsedSchedule.normalizeName(currentInstructor));

      if (isNewBlock) {
        currentInstructor = name;
        final alreadySeen = result.keys.any(
          (n) =>
              ParsedSchedule.normalizeName(n) ==
              ParsedSchedule.normalizeName(name),
        );
        if (!alreadySeen) {
          result[name] = _readGrid(rows, headerRow, dataEnd, dayColumns);
        }
      }
      gapStart = dataEnd;
    }
    return ParsedSchedule(result);
  }

  Map<int, Map<int, ScheduleDay>> _headers(List<List<String>> rows) {
    final headers = <int, Map<int, ScheduleDay>>{};
    for (var r = 0; r < rows.length; r++) {
      final days = _dayColumns(rows[r]);
      if (days.length >= _minDaysInHeader) headers[r] = days;
    }
    return headers;
  }

  Map<int, ScheduleDay> _dayColumns(List<String> row) {
    final days = <int, ScheduleDay>{};
    for (var c = 0; c < row.length; c++) {
      final day = ScheduleDay.tryParse(row[c]);
      if (day != null && !days.containsValue(day)) days[c] = day;
    }
    return days;
  }

  int _firstDayColumn(Map<int, ScheduleDay> dayColumns) =>
      dayColumns.keys.reduce((a, b) => a < b ? a : b);

  ClockTime? _rowTime(List<String> row, int firstDayColumn) {
    for (var c = firstDayColumn - 1; c >= 0; c--) {
      if (c >= row.length) continue;
      final time = ClockTime.tryParse(row[c]);
      if (time != null) return time;
    }
    return null;
  }

  /// Exclusive end of the grid body: one past the last row that has a
  /// time, stopping early at a "compensation" label row.
  int _dataEnd(
    List<List<String>> rows,
    int headerRow,
    int nextHeader,
    Map<int, ScheduleDay> dayColumns,
  ) {
    final firstDay = _firstDayColumn(dayColumns);
    var end = headerRow + 1;
    for (var r = headerRow + 1; r < nextHeader; r++) {
      final row = rows[r];
      final time = _rowTime(row, firstDay);
      if (time != null) {
        end = r + 1;
      } else if (row.any(_compensation.hasMatch)) {
        break;
      }
    }
    return end;
  }

  String? _findInstructor(
    List<List<String>> rows,
    int gapStart,
    int headerRow,
    Map<int, ScheduleDay> dayColumns,
  ) {
    final onHeader = [
      for (var c = 0; c < rows[headerRow].length; c++)
        if (!dayColumns.containsKey(c)) rows[headerRow][c],
    ].where(_isNameCandidate);
    if (onHeader.isNotEmpty) return onHeader.first.trim();

    for (var r = headerRow - 1; r >= gapStart; r--) {
      final candidates = rows[r].where(_isNameCandidate);
      if (candidates.isNotEmpty) return candidates.first.trim();
    }
    return null;
  }

  bool _isNameCandidate(String raw) {
    final text = raw.trim();
    if (text.isEmpty || text.length > 40) return false;
    if (!_letter.hasMatch(text) || _digit.hasMatch(text)) return false;
    if (_compensation.hasMatch(text)) return false;
    if (_nonNameWord.hasMatch(text) || _ignoredCell.hasMatch(text)) {
      return false;
    }
    if (ScheduleDay.tryParse(text) != null) return false;
    if (text.split(RegExp(r'\s+')).length > 4) return false;
    return true;
  }

  List<Group> _readGrid(
    List<List<String>> rows,
    int headerRow,
    int dataEnd,
    Map<int, ScheduleDay> dayColumns,
  ) {
    final firstDay = _firstDayColumn(dayColumns);
    final groups = <Group>[];
    for (var r = headerRow + 1; r < dataEnd; r++) {
      final row = rows[r];
      final time = _rowTime(row, firstDay);
      if (time == null) continue;
      for (final MapEntry(key: col, value: day) in dayColumns.entries) {
        if (col >= row.length) continue;
        final cell = row[col].trim().replaceAll(RegExp(r'\s+'), ' ');
        if (_isIgnoredCell(cell)) continue;
        groups.add(
          Group(
            day: day,
            time: time,
            course: cleanCourseName(cell),
            rawCell: cell,
          ),
        );
      }
    }
    return groups;
  }

  bool _isIgnoredCell(String cell) {
    if (cell.isEmpty) return true;
    if (!_letter.hasMatch(cell)) return true;
    if (RegExp(r'\d{4,}').hasMatch(cell)) return true;
    if (_ignoredCell.hasMatch(cell)) return true;
    if (_compensation.hasMatch(cell)) return true;
    if (RegExp(r'day\s*-?\s*off', caseSensitive: false).hasMatch(cell)) {
      return true;
    }
    if (ScheduleDay.tryParse(cell) != null) return true;
    return false;
  }
}
