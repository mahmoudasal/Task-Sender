import '../../../../core/error/api_result.dart';
import '../drive_link.dart';
import '../entities/tasks_progress.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../entities/task_entities.dart';

abstract interface class TasksRepository {
  /// Opens the system folder picker. Success(null) = cancelled.
  Future<ApiResult<TasksFolder?>> pickRootFolder();

  /// Downloads the tasks from a shared Drive folder or .zip into app
  /// storage. The previous copy is kept if anything fails.
  Future<ApiResult<TasksFolder>> downloadTasks(
    DriveLink link, {
    TasksProgressCallback? onProgress,
  });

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
