import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/schedule_day.dart';
import '../../../history/domain/entities/history_entry.dart';
import '../../../history/domain/repositories/history_repository.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../entities/group.dart';
import '../entities/parsed_schedule.dart';
import '../repositories/schedule_repository.dart';

/// Picks and stores a new schedule file. Success(null) = cancelled;
/// otherwise the instructor names found. A file import replaces any online
/// link, so the next daily refresh does not overwrite it.
class ImportSchedule {
  final ScheduleRepository _repository;
  final SettingsRepository _settings;
  const ImportSchedule(this._repository, this._settings);

  Future<ApiResult<List<String>?>> call() async {
    final result = await _repository.importSchedule();
    switch (result) {
      case Err(:final failure):
        return Err(failure);
      case Success(data: null):
        return const Success(null);
      case Success(:final data?):
        if (_settings.current.scheduleUrl != null) {
          final saved = await _settings.save(
            _settings.current.withoutScheduleLink(),
          );
          if (saved case Err(:final failure)) return Err(failure);
        }
        return Success(data.instructors);
    }
  }
}

class GetInstructors {
  final ScheduleRepository _repository;
  const GetInstructors(this._repository);

  Future<ApiResult<List<String>>> call() async {
    final result = await _repository.getSchedule();
    return switch (result) {
      Success(:final data) => Success(data?.instructors ?? const []),
      Err(:final failure) => Err(failure),
    };
  }
}

class GroupOverview {
  final Group group;
  final HistoryEntry? lastSent;
  const GroupOverview(this.group, this.lastSent);
}

class MyGroups {
  final ScheduleDay today;

  /// Today's groups, by time.
  final List<GroupOverview> todayGroups;

  /// The other days in Fri → Thu order, each sorted by time. Days without
  /// groups are omitted.
  final Map<ScheduleDay, List<GroupOverview>> otherDays;

  const MyGroups({
    required this.today,
    required this.todayGroups,
    required this.otherDays,
  });

  bool get isEmpty => todayGroups.isEmpty && otherDays.isEmpty;
}

/// The selected instructor's groups with their last sent task.
class GetMyGroups {
  final ScheduleRepository _schedule;
  final SettingsRepository _settings;
  final HistoryRepository _history;
  final DateTime Function() _now;

  const GetMyGroups(
    this._schedule,
    this._settings,
    this._history, {
    this._now = DateTime.now,
  });

  Future<ApiResult<MyGroups>> call() async {
    final instructor = _settings.current.instructorName;
    if (instructor == null) {
      return const Err(ValidationFailure('Pick your name in Settings.'));
    }

    final scheduleResult = await _schedule.getSchedule();
    final ParsedSchedule? schedule;
    switch (scheduleResult) {
      case Success(:final data):
        schedule = data;
      case Err(:final failure):
        return Err(failure);
    }
    if (schedule == null) {
      return const Err(ValidationFailure('Import your schedule sheet first.'));
    }
    final groups = schedule.groupsFor(instructor);
    if (groups == null) {
      return Err(
        ValidationFailure(
          '"$instructor" is not in the current sheet. Pick your name again.',
        ),
      );
    }

    final latest = (await _history.latestPerGroup()).dataOrNull ?? const {};
    final today = ScheduleDay.fromDate(_now());
    final byDay = <ScheduleDay, List<GroupOverview>>{};
    for (final g in groups) {
      byDay.putIfAbsent(g.day, () => []).add(GroupOverview(g, latest[g.key]));
    }
    for (final list in byDay.values) {
      list.sort((a, b) => a.group.time.compareTo(b.group.time));
    }

    return Success(
      MyGroups(
        today: today,
        todayGroups: byDay[today] ?? const [],
        otherDays: {
          for (final day in ScheduleDay.values)
            if (day != today && byDay[day] != null) day: byDay[day]!,
        },
      ),
    );
  }
}
