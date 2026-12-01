/// Days of the teaching week in schedule order (Friday → Thursday).
enum ScheduleDay {
  friday('Friday', DateTime.friday),
  saturday('Saturday', DateTime.saturday),
  sunday('Sunday', DateTime.sunday),
  monday('Monday', DateTime.monday),
  tuesday('Tuesday', DateTime.tuesday),
  wednesday('Wednesday', DateTime.wednesday),
  thursday('Thursday', DateTime.thursday);

  final String label;

  /// Matches [DateTime.weekday].
  final int dartWeekday;

  const ScheduleDay(this.label, this.dartWeekday);

  String get shortLabel => label.substring(0, 3);

  static ScheduleDay fromDate(DateTime date) =>
      values.firstWhere((d) => d.dartWeekday == date.weekday);

  static ScheduleDay? fromName(String name) =>
      values.where((d) => d.name == name).firstOrNull;

  /// Parses loose spellings found in sheets: "FRIDAY", "Thurs", "thu",
  /// "Sat.", Arabic names, ... Returns null when the text is not a day.
  static ScheduleDay? tryParse(String raw) {
    final text = raw.trim().toLowerCase().replaceAll(RegExp(r'[.\s]+$'), '');
    if (text.isEmpty) return null;
    for (final entry in _arabic.entries) {
      if (text == entry.key || text == 'ال${entry.key}') return entry.value;
    }
    if (text.length < 3 || !RegExp(r'^[a-z]+$').hasMatch(text)) return null;
    for (final day in values) {
      final full = day.name;
      if (full.startsWith(text)) return day;
    }
    return null;
  }

  /// The date of the occurrence of this weekday nearest to [now]
  /// (today counts; otherwise whichever of the previous / next occurrence
  /// is closer — they can never tie since the week has 7 days).
  DateTime nearestOccurrence(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final forward = (dartWeekday - today.weekday + 7) % 7;
    final offset = forward <= 3 ? forward : forward - 7;
    return DateTime(today.year, today.month, today.day + offset);
  }
}

const Map<String, ScheduleDay> _arabic = {
  'جمعة': ScheduleDay.friday,
  'سبت': ScheduleDay.saturday,
  'أحد': ScheduleDay.sunday,
  'احد': ScheduleDay.sunday,
  'اثنين': ScheduleDay.monday,
  'إثنين': ScheduleDay.monday,
  'ثلاثاء': ScheduleDay.tuesday,
  'اربعاء': ScheduleDay.wednesday,
  'أربعاء': ScheduleDay.wednesday,
  'خميس': ScheduleDay.thursday,
};
