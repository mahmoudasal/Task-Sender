import 'dart:io';

import 'package:excel/excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/utils/schedule_day.dart';
import 'package:task_sender/features/schedule/data/parser/schedule_parser.dart';

const _fixturePath = 'test/fixtures/schedule.xlsx';

List<int> _buildXlsx() {
  final excel = Excel.createExcel();
  excel.rename(excel.getDefaultSheet()!, 'Mahmoud Asal');
  final sheet = excel['Mahmoud Asal'];
  sheet.appendRow([TextCellValue('compensation')]);
  sheet.appendRow([
    TextCellValue(''),
    for (final d in [
      'Friday',
      'Saturday',
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
    ])
      TextCellValue(d),
  ]);
  // Time stored as a real Excel time, not text.
  sheet.appendRow([
    const TimeCellValue(hour: 10, minute: 0),
    TextCellValue('Robot Low L2'),
  ]);
  sheet.appendRow([
    TextCellValue('3:00 PM'),
    TextCellValue(''),
    TextCellValue('Python L1'),
  ]);
  return excel.encode()!;
}

void main() {
  const parser = ScheduleParser();

  test('parses a generated .xlsx including Excel time cells', () {
    final groups = parser.parse(_buildXlsx()).groupsFor('Mahmoud Asal')!;
    expect(groups.map((g) => '${g.day.label} ${g.time.label} ${g.course}'), [
      'Friday 10:00 AM Robot Low',
      'Saturday 3:00 PM Python',
    ]);
  });

  test('uses the sheet name when each sheet is one instructor', () {
    final excel = Excel.createExcel();
    excel.rename(excel.getDefaultSheet()!, 'NABIL ');
    excel['NABIL '].appendRow([TextCellValue('compensation')]);
    excel['NABIL '].appendRow([
      TextCellValue(''),
      for (final d in ['Friday', 'Saturday', 'Sunday', 'Monday'])
        TextCellValue(d),
    ]);
    excel['NABIL '].appendRow([
      TextCellValue('2:00 PM'),
      TextCellValue('Web L1'),
    ]);
    // A stray non-name cell must not become an instructor.
    excel['Kareem'].appendRow([TextCellValue('ءء')]);
    excel['Kareem'].appendRow([
      TextCellValue(''),
      for (final d in ['Friday', 'Saturday', 'Sunday', 'Monday'])
        TextCellValue(d),
    ]);
    excel['Kareem'].appendRow([
      TextCellValue('3:00 PM'),
      TextCellValue('AI L1'),
    ]);

    final schedule = parser.parse(excel.encode()!);
    expect(schedule.instructors, ['NABIL', 'Kareem']);
    expect(schedule.groupsFor('Kareem')!.single.course, 'AI');
  });

  test('throws FormatException for bytes that are not xlsx', () {
    expect(() => parser.parse([1, 2, 3, 4]), throwsFormatException);
  });

  test('throws FormatException for an xlsx without a schedule', () {
    final excel = Excel.createExcel();
    excel[excel.getDefaultSheet()!].appendRow([TextCellValue('nothing')]);
    expect(() => parser.parse(excel.encode()!), throwsFormatException);
  });

  final fixture = File(_fixturePath);
  group(
    'real schedule fixture',
    skip: fixture.existsSync() ? false : 'Add $_fixturePath to run',
    () {
      test('finds Mahmoud Asal with Friday 10:00 AM Robot Low', () {
        final schedule = parser.parse(fixture.readAsBytesSync());
        final groups = schedule.groupsFor('Mahmoud Asal');
        expect(groups, isNotNull, reason: 'found: ${schedule.instructors}');
        expect(
          groups!.any(
            (g) =>
                g.day == ScheduleDay.friday &&
                g.time.label == '10:00 AM' &&
                g.course == 'Robot Low',
          ),
          isTrue,
          reason: groups.join('\n'),
        );
        expect(
          groups.any(
            (g) =>
                g.day == ScheduleDay.friday &&
                g.time.label == '3:00 PM' &&
                g.course == 'Mobil App',
          ),
          isTrue,
          reason: groups.join('\n'),
        );
        expect(groups.length, 23);
      });

      test('takes instructor names from the worksheet tabs', () {
        final schedule = parser.parse(fixture.readAsBytesSync());
        expect(
          schedule.instructors,
          containsAll(['Mahmoud Asal', 'NABIL', 'Kareem', 'Adham']),
        );
        expect(schedule.instructors, isNot(contains('ءء')));
      });

      test('ignores the compensation grid (second grid of a sheet)', () {
        final schedule = parser.parse(fixture.readAsBytesSync());
        // "Robot l3" only appears in Adham's compensation grid.
        final adham = schedule.groupsFor('Adham')!;
        expect(
          adham.any((g) => g.day == ScheduleDay.tuesday && g.course == 'Robot'),
          isFalse,
        );
      });
    },
  );
}
