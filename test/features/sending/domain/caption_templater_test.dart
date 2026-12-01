import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/utils/clock_time.dart';
import 'package:task_sender/core/utils/schedule_day.dart';
import 'package:task_sender/features/schedule/domain/entities/group.dart';
import 'package:task_sender/features/sending/domain/caption_templater.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/tasks/domain/entities/task_entities.dart';

void main() {
  const group = Group(
    day: ScheduleDay.friday,
    time: ClockTime(10, 0),
    course: 'Python',
    rawCell: 'Python L1',
  );
  const task = TaskFile(
    course: FolderItem(id: 'c', name: 'Python'),
    level: FolderItem(id: 'l', name: 'L3'),
    session: FolderItem(id: 's', name: 'Session 3.pdf'),
  );
  // Tuesday 1 Dec 2026 → nearest Friday is 4 Dec.
  final now = DateTime(2026, 12, 1, 9);

  test('renders the default template', () {
    final text = CaptionTemplater.render(
      AppSettings.defaultCaptionTemplate,
      CaptionValues.from(group, task, now),
    );
    expect(text, '📘 Python\n🗓 Friday – 10:00 AM\nTask: Session 3');
  });

  test('fills every placeholder', () {
    final text = CaptionTemplater.render(
      '{course}|{day}|{time}|{date}|{level}|{session}',
      CaptionValues.from(group, task, now),
    );
    expect(text, 'Python|Friday|10:00 AM|Fri 4 Dec 2026|L3|Session 3');
  });

  test('accepts {sessionFileName} as an alias', () {
    final text = CaptionTemplater.render(
      'Task: {sessionFileName}',
      CaptionValues.sample,
    );
    expect(text, 'Task: Session 3');
  });

  test('leaves unknown placeholders untouched', () {
    expect(
      CaptionTemplater.render('{course} {unknown}', CaptionValues.sample),
      'Python {unknown}',
    );
  });

  test('{date} uses the previous occurrence when it is closer', () {
    const sunday = Group(
      day: ScheduleDay.sunday,
      time: ClockTime(15, 0),
      course: 'Web',
      rawCell: 'Web',
    );
    final text = CaptionTemplater.render(
      '{date}',
      CaptionValues.from(sunday, task, now),
    );
    expect(text, 'Sun 29 Nov 2026');
  });
}
