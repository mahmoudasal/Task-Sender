import '../../../../core/utils/clock_time.dart';
import '../../../../core/utils/schedule_day.dart';

/// One class group: a non-empty cell of the instructor's regular grid.
class Group {
  final ScheduleDay day;
  final ClockTime time;

  /// Cleaned course name (levels stripped), e.g. "Python".
  final String course;

  /// The cell text as written in the sheet, e.g. "Python L1".
  final String rawCell;

  const Group({
    required this.day,
    required this.time,
    required this.course,
    required this.rawCell,
  });

  /// Stable identity used by history: day + time + course.
  String get key => GroupKey.build(day, time, course);

  @override
  bool operator ==(Object other) =>
      other is Group && other.key == key && other.rawCell == rawCell;

  @override
  int get hashCode => Object.hash(key, rawCell);

  @override
  String toString() => 'Group(${day.label} ${time.label} $course)';
}

/// Encodes/decodes group keys stored in history ("friday|10:00 AM|Python").
abstract final class GroupKey {
  static String build(ScheduleDay day, ClockTime time, String course) =>
      '${day.name}|${time.label}|$course';

  /// Human label for a stored key: "Python · Fri 10:00 AM".
  static String describe(String key) {
    final parts = key.split('|');
    if (parts.length < 3) return key;
    final day = ScheduleDay.fromName(parts[0]);
    final course = parts.sublist(2).join('|');
    return '$course · ${day?.shortLabel ?? parts[0]} ${parts[1]}';
  }
}
