import 'package:flutter_test/flutter_test.dart';
import 'package:task_sender/features/schedule/domain/google_sheet_link.dart';

void main() {
  group('googleSheetExportUrl', () {
    test('converts a Drive-hosted .xlsx link opened in Sheets', () {
      expect(
        googleSheetExportUrl(
          'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/edit?usp=drivesdk&ouid=105009200843605304589&rtpof=true&sd=true',
        ),
        'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/export?format=xlsx',
      );
    });

    test('converts a native sheet link with gid fragment', () {
      expect(
        googleSheetExportUrl(
          '  https://docs.google.com/spreadsheets/d/1AbCdEfGhIjKlMnOpQrStUvWxYz_0123456789/edit#gid=0 ',
        ),
        'https://docs.google.com/spreadsheets/d/1AbCdEfGhIjKlMnOpQrStUvWxYz_0123456789/export?format=xlsx',
      );
    });

    test('converts a "Publish to web" link', () {
      expect(
        googleSheetExportUrl(
          'https://docs.google.com/spreadsheets/d/e/2PACX-1vQabcdefghijklmnop/pubhtml',
        ),
        'https://docs.google.com/spreadsheets/d/e/2PACX-1vQabcdefghijklmnop/pub?output=xlsx',
      );
    });

    test('rejects other hosts and non-links', () {
      expect(
        googleSheetExportUrl('https://example.com/spreadsheets/d/x'),
        isNull,
      );
      expect(googleSheetExportUrl('hello'), isNull);
      expect(
        googleSheetExportUrl('https://docs.google.com/document/d/abc'),
        isNull,
      );
    });
  });

  group('isScheduleStale', () {
    final morning = DateTime(2026, 12, 1, 8, 5);

    test('is stale when never downloaded', () {
      expect(isScheduleStale(null, morning), isTrue);
    });

    test('is fresh when downloaded earlier the same day', () {
      expect(isScheduleStale(DateTime(2026, 12, 1, 0, 1), morning), isFalse);
    });

    test('is stale when downloaded yesterday evening', () {
      expect(isScheduleStale(DateTime(2026, 11, 30, 23, 59), morning), isTrue);
    });
  });
}
