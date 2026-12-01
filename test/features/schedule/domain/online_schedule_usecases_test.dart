import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:task_sender/core/error/api_result.dart';
import 'package:task_sender/core/error/failure.dart';
import 'package:task_sender/features/schedule/domain/entities/parsed_schedule.dart';
import 'package:task_sender/features/schedule/domain/repositories/schedule_repository.dart';
import 'package:task_sender/features/schedule/domain/usecases/online_schedule_usecases.dart';
import 'package:task_sender/features/schedule/domain/usecases/schedule_usecases.dart';
import 'package:task_sender/features/settings/domain/entities/app_settings.dart';
import 'package:task_sender/features/settings/domain/repositories/settings_repository.dart';

class _MockScheduleRepository extends Mock implements ScheduleRepository {}

/// In-memory settings store.
class _FakeSettings implements SettingsRepository {
  @override
  AppSettings current;
  _FakeSettings(this.current);

  @override
  Future<ApiResult<AppSettings>> save(AppSettings settings) async {
    current = settings;
    return Success(settings);
  }
}

const _url = 'https://docs.google.com/spreadsheets/d/ID/export?format=xlsx';
const _schedule = ParsedSchedule({'Mahmoud Asal': [], 'NABIL': []});

void main() {
  late _MockScheduleRepository schedule;
  final morning = DateTime(2026, 12, 1, 8, 5);

  setUp(() {
    schedule = _MockScheduleRepository();
    when(() => schedule.downloadSchedule(any()))
        .thenAnswer((_) async => const Success(_schedule));
  });

  group('RefreshOnlineSchedule', () {
    test('does nothing for a file-imported schedule', () async {
      final settings = _FakeSettings(const AppSettings());
      final result = await RefreshOnlineSchedule(
        schedule,
        settings,
        now: () => morning,
      )();
      expect(result.dataOrNull, ScheduleRefresh.notLinked);
      verifyNever(() => schedule.downloadSchedule(any()));
    });

    test('skips when already downloaded today', () async {
      final settings = _FakeSettings(
        AppSettings(
          scheduleUrl: _url,
          scheduleUpdatedAt: DateTime(2026, 12, 1, 7),
        ),
      );
      final result = await RefreshOnlineSchedule(
        schedule,
        settings,
        now: () => morning,
      )();
      expect(result.dataOrNull, ScheduleRefresh.upToDate);
      verifyNever(() => schedule.downloadSchedule(any()));
    });

    test('downloads on the first open of a new day', () async {
      final settings = _FakeSettings(
        AppSettings(
          scheduleUrl: _url,
          scheduleUpdatedAt: DateTime(2026, 11, 30, 21),
        ),
      );
      final result = await RefreshOnlineSchedule(
        schedule,
        settings,
        now: () => morning,
      )();
      expect(result.dataOrNull, ScheduleRefresh.updated);
      verify(() => schedule.downloadSchedule(_url)).called(1);
      expect(settings.current.scheduleUpdatedAt, morning);
    });

    test('force downloads even if updated today', () async {
      final settings = _FakeSettings(
        AppSettings(scheduleUrl: _url, scheduleUpdatedAt: morning),
      );
      await RefreshOnlineSchedule(schedule, settings, now: () => morning)(
        force: true,
      );
      verify(() => schedule.downloadSchedule(_url)).called(1);
    });

    test('keeps the old timestamp when the download fails', () async {
      when(() => schedule.downloadSchedule(any()))
          .thenAnswer((_) async => const Err(NetworkFailure('offline')));
      final yesterday = DateTime(2026, 11, 30, 21);
      final settings = _FakeSettings(
        AppSettings(scheduleUrl: _url, scheduleUpdatedAt: yesterday),
      );
      final result = await RefreshOnlineSchedule(
        schedule,
        settings,
        now: () => morning,
      )();
      expect(result, isA<Err<ScheduleRefresh>>());
      expect(settings.current.scheduleUpdatedAt, yesterday);
    });
  });

  group('LinkOnlineSchedule', () {
    test('rejects a link that is not Google Sheets', () async {
      final settings = _FakeSettings(const AppSettings());
      final result = await LinkOnlineSchedule(schedule, settings)(
        'https://example.com/file.xlsx',
      );
      expect(result, isA<Err<List<String>>>());
      verifyNever(() => schedule.downloadSchedule(any()));
      expect(settings.current.scheduleUrl, isNull);
    });

    test('downloads, then saves the export URL and time', () async {
      final settings = _FakeSettings(const AppSettings());
      final result =
          await LinkOnlineSchedule(schedule, settings, now: () => morning)(
            'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/edit?usp=drivesdk',
          );
      expect(result.dataOrNull, ['Mahmoud Asal', 'NABIL']);
      expect(
        settings.current.scheduleUrl,
        'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/export?format=xlsx',
      );
      expect(settings.current.scheduleUpdatedAt, morning);
    });

    test('does not save the link when the first download fails', () async {
      when(() => schedule.downloadSchedule(any()))
          .thenAnswer((_) async => const Err(ValidationFailure('not shared')));
      final settings = _FakeSettings(const AppSettings());
      await LinkOnlineSchedule(schedule, settings)(
        'https://docs.google.com/spreadsheets/d/13L5PA2CH1xFY-zwEZSGE-VpWklwD-2Zv/edit',
      );
      expect(settings.current.scheduleUrl, isNull);
    });
  });

  test('importing a file removes the online link', () async {
    when(() => schedule.importSchedule())
        .thenAnswer((_) async => const Success(_schedule));
    final settings = _FakeSettings(
      AppSettings(
        scheduleUrl: _url,
        scheduleUpdatedAt: morning,
        instructorName: 'Mahmoud Asal',
      ),
    );
    final result = await ImportSchedule(schedule, settings)();
    expect(result.dataOrNull, ['Mahmoud Asal', 'NABIL']);
    expect(settings.current.scheduleUrl, isNull);
    expect(settings.current.scheduleUpdatedAt, isNull);
    expect(settings.current.instructorName, 'Mahmoud Asal');
  });
}
