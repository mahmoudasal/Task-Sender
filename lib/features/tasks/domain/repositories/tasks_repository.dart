import '../../../../core/error/api_result.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../entities/task_entities.dart';

abstract interface class TasksRepository {
  /// Opens the system folder picker. Success(null) = cancelled.
  Future<ApiResult<TasksFolder?>> pickRootFolder();

  /// Course folders in the root, naturally sorted.
  Future<ApiResult<List<FolderItem>>> listCourses(TasksFolder root);

  /// Level folders inside a course, naturally sorted.
  Future<ApiResult<List<FolderItem>>> listLevels(
    TasksFolder root,
    FolderItem course,
  );

  /// Session PDFs inside a level, naturally sorted.
  Future<ApiResult<List<FolderItem>>> listSessions(
    TasksFolder root,
    FolderItem level,
  );

  /// Drops cached listings so the next call re-reads storage.
  void clearCache();
}
