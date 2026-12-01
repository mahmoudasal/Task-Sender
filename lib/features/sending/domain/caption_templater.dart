import 'package:intl/intl.dart';

import '../../schedule/domain/entities/group.dart';
import '../../tasks/domain/entities/task_entities.dart';

/// Values substituted into the caption template.
class CaptionValues {
  final String course;
  final String day;
  final String time;
  final String date;
  final String level;
  final String session;

  const CaptionValues({
    required this.course,
    required this.day,
    required this.time,
    required this.date,
    required this.level,
    required this.session,
  });

  /// `{date}` is the group's weekday occurrence nearest to [now]
  /// (today if it is that day), formatted like "Fri 4 Dec 2026".
  factory CaptionValues.from(Group group, TaskFile task, DateTime now) {
    return CaptionValues(
      course: group.course,
      day: group.day.label,
      time: group.time.label,
      date: DateFormat(
        'EEE d MMM yyyy',
        'en_US',
      ).format(group.day.nearestOccurrence(now)),
      level: task.level.name,
      session: task.sessionName,
    );
  }

  /// Sample values for the template preview in Settings.
  static const sample = CaptionValues(
    course: 'Python',
    day: 'Friday',
    time: '10:00 AM',
    date: 'Fri 4 Dec 2026',
    level: 'L1',
    session: 'Session 3',
  );
}

abstract final class CaptionTemplater {
  static const placeholders = [
    '{course}',
    '{day}',
    '{time}',
    '{date}',
    '{level}',
    '{session}',
  ];

  static final RegExp _token = RegExp(r'\{(\w+)\}');

  /// Replaces known placeholders; unknown `{tokens}` are left untouched.
  /// `{sessionFileName}` is accepted as an alias of `{session}`.
  static String render(String template, CaptionValues v) {
    return template.replaceAllMapped(_token, (m) {
      return switch (m.group(1)) {
            'course' => v.course,
            'day' => v.day,
            'time' => v.time,
            'date' => v.date,
            'level' => v.level,
            'session' || 'sessionFileName' => v.session,
            _ => null,
          } ??
          m.group(0)!;
    });
  }
}
