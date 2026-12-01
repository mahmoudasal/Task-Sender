/// A wall-clock time parsed from schedule text, kept Flutter-free so the
/// domain layer can use it.
class ClockTime implements Comparable<ClockTime> {
  final int hour; // 0..23
  final int minute; // 0..59

  const ClockTime(this.hour, this.minute);

  int get minutesOfDay => hour * 60 + minute;

  /// "10:00 AM", "5:30 PM".
  String get label {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'AM' : 'PM';
    return '$h12:${minute.toString().padLeft(2, '0')} $suffix';
  }

  static final RegExp _pattern = RegExp(
    r'^\s*(\d{1,2})(?:[:.](\d{2}))?(?::\d{2})?\s*([ap])?\.?\s*m?\.?\b',
    caseSensitive: false,
  );

  /// Parses "10:00 AM", "5:30PM", "10 am", "17:30", "10:00:00".
  /// Only the start of the text is read, so "10:00 - 12:00" → 10:00.
  /// A bare hour without minutes or AM/PM is rejected (too ambiguous).
  static ClockTime? tryParse(String raw) {
    final m = _pattern.firstMatch(raw);
    if (m == null) return null;
    var hour = int.parse(m.group(1)!);
    final minute = m.group(2) == null ? 0 : int.parse(m.group(2)!);
    final ampm = m.group(3)?.toLowerCase();
    if (m.group(2) == null && ampm == null) return null;
    if (minute > 59) return null;
    if (ampm != null) {
      if (hour < 1 || hour > 12) return null;
      if (ampm == 'p' && hour != 12) hour += 12;
      if (ampm == 'a' && hour == 12) hour = 0;
    } else if (hour > 23) {
      return null;
    }
    return ClockTime(hour, minute);
  }

  /// Excel stores times as a fraction of a day.
  static ClockTime? fromDayFraction(double fraction) {
    if (fraction < 0 || fraction >= 1) return null;
    final total = (fraction * 24 * 60).round() % (24 * 60);
    return ClockTime(total ~/ 60, total % 60);
  }

  @override
  int compareTo(ClockTime other) => minutesOfDay.compareTo(other.minutesOfDay);

  @override
  bool operator ==(Object other) =>
      other is ClockTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => label;
}
