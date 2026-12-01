import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../google_sheet_link.dart';
import '../repositories/schedule_repository.dart';

/// Links the schedule to a Google Sheet: validates the link, downloads it
/// once right away, then saves the link. Returns the instructor names.
class LinkOnlineSchedule {
  final ScheduleRepository _schedule;
  final SettingsRepository _settings;
  final DateTime Function() _now;

  const LinkOnlineSchedule(
    this._schedule,
    this._settings, {
    this._now = DateTime.now,
  });

  Future<ApiResult<List<String>>> call(String link) async {
    final url = googleSheetExportUrl(link);
    if (url == null) {
      return const Err(
        ValidationFailure(
          'Paste a Google Sheets link (docs.google.com/spreadsheets/…).',
        ),
      );
    }
    final downloaded = await _schedule.downloadSchedule(url);
    switch (downloaded) {
      case Err(:final failure):
        return Err(failure);
      case Success(:final data):
        final saved = await _settings.save(
          _settings.current.copyWith(
            scheduleUrl: url,
            scheduleUpdatedAt: _now(),
          ),
        );
        if (saved case Err(:final failure)) return Err(failure);
        return Success(data.instructors);
    }
  }
}

/// Stops using the online sheet; the last downloaded copy stays.
class UnlinkOnlineSchedule {
  final SettingsRepository _settings;
  const UnlinkOnlineSchedule(this._settings);

  Future<ApiResult<void>> call() async {
    final saved = await _settings.save(_settings.current.withoutScheduleLink());
    return switch (saved) {
      Success() => const Success(null),
      Err(:final failure) => Err(failure),
    };
  }
}

/// Result of a refresh attempt.
enum ScheduleRefresh {
  /// No online link configured (file-imported schedule).
  notLinked,

  /// Already downloaded today; nothing done.
  upToDate,

  /// Downloaded a fresh copy.
  updated,
}

/// Downloads the linked sheet the first time the app is opened each day
/// (or always when [force] is set). On failure the stored copy is kept
/// and the failure is returned so the UI can say it is stale.
class RefreshOnlineSchedule {
  final ScheduleRepository _schedule;
  final SettingsRepository _settings;
  final DateTime Function() _now;

  const RefreshOnlineSchedule(
    this._schedule,
    this._settings, {
    this._now = DateTime.now,
  });

  Future<ApiResult<ScheduleRefresh>> call({bool force = false}) async {
    final settings = _settings.current;
    final url = settings.scheduleUrl;
    if (url == null) return const Success(ScheduleRefresh.notLinked);
    final now = _now();
    if (!force && !isScheduleStale(settings.scheduleUpdatedAt, now)) {
      return const Success(ScheduleRefresh.upToDate);
    }

    final downloaded = await _schedule.downloadSchedule(url);
    if (downloaded case Err(:final failure)) return Err(failure);

    final saved = await _settings.save(
      _settings.current.copyWith(scheduleUpdatedAt: now),
    );
    return switch (saved) {
      Success() => const Success(ScheduleRefresh.updated),
      Err(:final failure) => Err(failure),
    };
  }
}
