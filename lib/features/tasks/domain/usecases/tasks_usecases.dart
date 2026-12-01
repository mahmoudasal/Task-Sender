import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../entities/task_entities.dart';
import '../folder_matcher.dart';
import '../repositories/tasks_repository.dart';

/// Opens the folder picker and stores the chosen root. Success(null) =
/// cancelled.
class PickTasksFolder {
  final TasksRepository _tasks;
  final SettingsRepository _settings;
  const PickTasksFolder(this._tasks, this._settings);

  Future<ApiResult<TasksFolder?>> call() async {
    final picked = await _tasks.pickRootFolder();
    switch (picked) {
      case Err(:final failure):
        return Err(failure);
      case Success(data: null):
        return const Success(null);
      case Success(:final data?):
        final saved = await _settings.save(
          _settings.current.withPickedTasksFolder(data),
        );
        return switch (saved) {
          Success() => Success(data),
          Err(:final failure) => Err(failure),
        };
    }
  }
}

class CourseChoices {
  final List<FolderItem> courses;

  /// Index of the folder that best matches the group's course, if any.
  final int? suggestedIndex;
  const CourseChoices(this.courses, this.suggestedIndex);
}

ApiResult<TasksFolder> _requireRoot(SettingsRepository settings) {
  final root = settings.current.tasksFolder;
  return root == null
      ? const Err(
          FolderPermissionFailure('Pick your tasks folder in Settings first.'),
        )
      : Success(root);
}

class GetCourseChoices {
  final TasksRepository _tasks;
  final SettingsRepository _settings;
  const GetCourseChoices(this._tasks, this._settings);

  Future<ApiResult<CourseChoices>> call(String groupCourse) async {
    final root = _requireRoot(_settings);
    final ApiResult<List<FolderItem>> result = switch (root) {
      Success(:final data) => await _tasks.listCourses(data),
      Err(:final failure) => Err(failure),
    };
    return switch (result) {
      Success(:final data) => Success(
        CourseChoices(
          data,
          FolderMatcher.bestMatch(
            groupCourse,
            data.map((c) => c.name).toList(),
          ),
        ),
      ),
      Err(:final failure) => Err(failure),
    };
  }
}

class GetLevels {
  final TasksRepository _tasks;
  final SettingsRepository _settings;
  const GetLevels(this._tasks, this._settings);

  Future<ApiResult<List<FolderItem>>> call(FolderItem course) async {
    return switch (_requireRoot(_settings)) {
      Success(:final data) => _tasks.listLevels(data, course),
      Err(:final failure) => Err(failure),
    };
  }
}

class GetSessions {
  final TasksRepository _tasks;
  final SettingsRepository _settings;
  const GetSessions(this._tasks, this._settings);

  Future<ApiResult<List<FolderItem>>> call(FolderItem level) async {
    return switch (_requireRoot(_settings)) {
      Success(:final data) => _tasks.listSessions(data, level),
      Err(:final failure) => Err(failure),
    };
  }
}

class RescanTasks {
  final TasksRepository _tasks;
  const RescanTasks(this._tasks);

  void call() => _tasks.clearCache();
}
