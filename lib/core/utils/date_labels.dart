import 'package:intl/intl.dart';

/// Short display date: "Today", "Yesterday", "Mon 30 Nov", or with year
/// when not the current year.
String shortDateLabel(DateTime date, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final d = DateTime(date.year, date.month, date.day);
  final t = DateTime(today.year, today.month, today.day);
  final diff = t.difference(d).inDays;
  if (diff == 0) return 'Today';
  if (diff == 1) return 'Yesterday';
  final pattern = date.year == today.year ? 'EEE d MMM' : 'd MMM yyyy';
  return DateFormat(pattern, 'en_US').format(date);
}
