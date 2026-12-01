import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/utils/clock_time.dart';
import 'package:task_sender/core/utils/schedule_day.dart';
import 'package:task_sender/features/schedule/data/parser/schedule_grid_parser.dart';
import 'package:task_sender/features/schedule/domain/entities/group.dart';

const _days = [
  'Friday',
  'Saturday',
  'Sunday',
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
];

/// A small but messy two-instructor sheet mirroring the real layout.
List<List<String>> _sampleSheet() => [
  ['Instructors schedule'],
  [],
  ['Mahmoud Asal'],
  ['', ..._days],
  ['10:00 AM', 'Robot Low L2', '', 'Day off', '', '', '', ''],
  ['3:00 PM', '', 'Python L1', '', 'Web OnLine L5', '', 'تعويض', ''],
  ['5:30 PM', '', '', '', '', 'Mobil App L1', 'DAY OFF', 'Robot l 6'],
  [],
  ['compensation'],
  ['', ..._days],
  ['10:00 AM', 'Scratch L3', '', '', '', '', '', ''],
  [],
  // Second block, columns shifted right by two and "Thurs" spelling.
  ['', '', 'NABIL'],
  [
    '',
    '',
    'Time',
    'FRIDAY',
    'saturday',
    'Sunday',
    'MONDAY',
    'Tuesday',
    'Wednesday',
    'Thurs',
  ],
  ['', '', '11:00 AM', '', 'Python L2', '', '', '', '', ''],
  ['', '', '1:00 PM', 'Robot L1', '', '', '', '', '', 'Web pr L3'],
  [],
  ['', '', 'compensation'],
  ['', '', '', ..._days],
  ['', '', '9:00 AM', 'Python L4'],
  // Third block with Arabic letters in the name.
  ['Kareem ءء'],
  ['', ..._days],
  ['6:00 PM', '', '', '', '', '', '', 'Scratch L1'],
];

void main() {
  const parser = ScheduleGridParser();

  test('finds every instructor block', () {
    final result = parser.parse(_sampleSheet());
    expect(result.instructors, ['Mahmoud Asal', 'NABIL', 'Kareem ءء']);
  });

  test('reads the first grid of a block as groups', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('Mahmoud Asal')!;
    expect(
      groups.map((g) => '${g.day.label} ${g.time.label} ${g.course}'),
      unorderedEquals([
        'Friday 10:00 AM Robot Low',
        'Saturday 3:00 PM Python',
        'Monday 3:00 PM Web',
        'Tuesday 5:30 PM Mobil App',
        'Thursday 5:30 PM Robot',
      ]),
    );
  });

  test('ignores the compensation grid', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('Mahmoud Asal')!;
    expect(groups.any((g) => g.course == 'Scratch'), isFalse);
  });

  test('ignores Day off and تعويض cells', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('Mahmoud Asal')!;
    expect(groups.any((g) => g.day == ScheduleDay.sunday), isFalse);
    expect(groups.any((g) => g.day == ScheduleDay.wednesday), isFalse);
  });

  test('handles offset columns and "Thurs" header', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('nabil')!;
    expect(
      groups.map((g) => '${g.day.label} ${g.time.label} ${g.course}'),
      unorderedEquals([
        'Saturday 11:00 AM Python',
        'Friday 1:00 PM Robot',
        'Thursday 1:00 PM Web',
      ]),
    );
  });

  test('keeps the raw cell text', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('Mahmoud Asal')!;
    final web = groups.firstWhere((g) => g.course == 'Web');
    expect(web.rawCell, 'Web OnLine L5');
  });

  test('builds group keys from day, time and course', () {
    final groups = parser.parse(_sampleSheet()).groupsFor('Kareem ءء')!;
    expect(groups.single.key, 'thursday|6:00 PM|Scratch');
    expect(groups.single.time, const ClockTime(18, 0));
  });

  test('returns no instructors for a sheet without day headers', () {
    final result = parser.parse([
      ['hello', 'world'],
      ['10:00 AM', 'Python'],
    ]);
    expect(result.instructors, isEmpty);
  });

  test('survives empty and ragged rows', () {
    final result = parser.parse([
      [],
      ['Solo'],
      ['', 'Friday', 'Saturday', 'Sunday', 'Monday'],
      ['10:00 AM'],
      ['11:00 AM', 'Python L1', '', '', '', '', '', '', '', ''],
    ]);
    expect(result.groupsFor('Solo')!.single.course, 'Python');
  });

  test('GroupKey.describe gives a readable label', () {
    expect(
      GroupKey.describe('friday|10:00 AM|Python'),
      'Python · Fri 10:00 AM',
    );
  });
}
