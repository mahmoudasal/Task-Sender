import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/core/utils/clock_time.dart';
import 'package:task_sender/core/utils/course_name.dart';
import 'package:task_sender/core/utils/natural_sort.dart';
import 'package:task_sender/core/utils/schedule_day.dart';

void main() {
  group('naturalCompare', () {
    test('sorts embedded numbers numerically', () {
      final list = ['Session 10.pdf', 'Session 2.pdf', 'Session 1.pdf']
        ..sort(naturalCompare);
      expect(list, ['Session 1.pdf', 'Session 2.pdf', 'Session 10.pdf']);
    });

    test('is case-insensitive', () {
      final list = ['b', 'A', 'c']..sort(naturalCompare);
      expect(list, ['A', 'b', 'c']);
    });

    test('orders level folders L2 before L10', () {
      final list = ['L10', 'L2', 'L1']..sort(naturalCompare);
      expect(list, ['L1', 'L2', 'L10']);
    });
  });

  group('cleanCourseName', () {
    test('strips level token', () {
      expect(cleanCourseName('Python L1'), 'Python');
    });

    test('strips spaced lowercase level token', () {
      expect(cleanCourseName('Robot l 6'), 'Robot');
    });

    test('strips online in any case', () {
      expect(cleanCourseName('Web OnLine L5'), 'Web');
    });

    test('strips pr and private', () {
      expect(cleanCourseName('Scratch PR L2'), 'Scratch');
      expect(cleanCourseName('Python private'), 'Python');
    });

    test('keeps multi-word names', () {
      expect(cleanCourseName('Mobil App L1'), 'Mobil App');
      expect(cleanCourseName('Robot Low L2'), 'Robot Low');
    });

    test('strips a level glued to the course word', () {
      expect(cleanCourseName('webl5'), 'web');
      expect(cleanCourseName('WEBL2'), 'WEB');
      expect(cleanCourseName('WEbl1'), 'WEb');
    });

    test('strips the misspelt "pravite"', () {
      expect(cleanCourseName('python pravite l1'), 'python');
    });

    test('does not cut words that merely contain l + digit', () {
      expect(cleanCourseName('Html5'), 'Html5');
    });

    test('falls back to raw text when everything is stripped', () {
      expect(cleanCourseName('Online'), 'Online');
    });
  });

  group('ClockTime.tryParse', () {
    test('parses 12-hour formats', () {
      expect(ClockTime.tryParse('10:00 AM'), const ClockTime(10, 0));
      expect(ClockTime.tryParse('5:30 PM'), const ClockTime(17, 30));
      expect(ClockTime.tryParse('5:30PM'), const ClockTime(17, 30));
      expect(ClockTime.tryParse('12:15 am'), const ClockTime(0, 15));
      expect(ClockTime.tryParse('12:00 PM'), const ClockTime(12, 0));
      expect(ClockTime.tryParse('10 am'), const ClockTime(10, 0));
    });

    test('parses 24-hour and seconds formats', () {
      expect(ClockTime.tryParse('17:30'), const ClockTime(17, 30));
      expect(ClockTime.tryParse('10:00:00'), const ClockTime(10, 0));
    });

    test('reads only the start of a range', () {
      expect(ClockTime.tryParse('10:00 - 12:00'), const ClockTime(10, 0));
    });

    test('rejects non-times', () {
      expect(ClockTime.tryParse('Python L1'), isNull);
      expect(ClockTime.tryParse('10'), isNull);
      expect(ClockTime.tryParse('25:00'), isNull);
      expect(ClockTime.tryParse(''), isNull);
    });

    test('formats label', () {
      expect(const ClockTime(17, 5).label, '5:05 PM');
      expect(const ClockTime(0, 0).label, '12:00 AM');
    });

    test('converts Excel day fractions', () {
      expect(ClockTime.fromDayFraction(0.5), const ClockTime(12, 0));
      expect(ClockTime.fromDayFraction(10 / 24), const ClockTime(10, 0));
      expect(ClockTime.fromDayFraction(1.5), isNull);
    });
  });

  group('ScheduleDay', () {
    test('parses loose spellings', () {
      expect(ScheduleDay.tryParse('FRIDAY'), ScheduleDay.friday);
      expect(ScheduleDay.tryParse('Thurs'), ScheduleDay.thursday);
      expect(ScheduleDay.tryParse(' sat. '), ScheduleDay.saturday);
      expect(ScheduleDay.tryParse('الجمعة'), ScheduleDay.friday);
      expect(ScheduleDay.tryParse('Time'), isNull);
      expect(ScheduleDay.tryParse('Su'), isNull);
    });

    test('nearestOccurrence returns today on the same weekday', () {
      final friday = DateTime(2026, 12, 4); // a Friday
      expect(ScheduleDay.friday.nearestOccurrence(friday), friday);
    });

    test('nearestOccurrence picks upcoming day when closer', () {
      final tuesday = DateTime(2026, 12, 1);
      expect(
        ScheduleDay.wednesday.nearestOccurrence(tuesday),
        DateTime(2026, 12, 2),
      );
    });

    test('nearestOccurrence picks previous day when closer', () {
      final tuesday = DateTime(2026, 12, 1);
      expect(
        ScheduleDay.monday.nearestOccurrence(tuesday),
        DateTime(2026, 11, 30),
      );
    });
  });
}
