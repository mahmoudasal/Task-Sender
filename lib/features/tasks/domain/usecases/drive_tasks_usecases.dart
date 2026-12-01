import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../../settings/domain/repositories/settings_repository.dart';
import '../drive_link.dart';
import '../entities/tasks_progress.dart';
import '../repositories/tasks_repository.dart';

/// Downloads the tasks from a Google Drive link — a shared folder
/// (Course / Level / Session.pdf) or a .zip of it — onto the phone, and
/// makes that the tasks folder used for sending.
class DownloadTasksFromDrive {
  final TasksRepository _tasks;
  final SettingsRepository _settings;
  final DateTime Function() _now;

  const DownloadTasksFromDrive(
    this._tasks,
    this._settings, {
    this._now = DateTime.now,
  });

  Future<ApiResult<TasksFolder>> call(
    String link, {
    TasksProgressCallback? onProgress,
  }) async {
    final parsed = DriveLink.parse(link);
    if (parsed is NotDriveLink) {
      return const Err(
        ValidationFailure(
          'Paste a Google Drive folder link (drive.google.com/drive/folders/…) '
          'or a .zip file link.',
        ),
      );
    }
    final result = await _tasks.downloadTasks(parsed, onProgress: onProgress);
    if (result case Err(:final failure)) return Err(failure);
    final folder = result.dataOrNull!;
    final saved = await _settings.save(
      _settings.current.copyWith(
        tasksFolder: folder,
        tasksDriveLink: link.trim(),
        tasksUpdatedAt: _now(),
      ),
    );
    return switch (saved) {
      Success() => Success(folder),
      Err(:final failure) => Err(failure),
    };
  }
}

/// Downloads the tasks again from the saved Drive link (after the content
/// on Drive changed). The old copy stays if the download fails.
class UpdateTasksFromDrive {
  final DownloadTasksFromDrive _download;
  final SettingsRepository _settings;

  const UpdateTasksFromDrive(this._download, this._settings);

  Future<ApiResult<TasksFolder>> call({TasksProgressCallback? onProgress}) {
    final link = _settings.current.tasksDriveLink;
    if (link == null) {
      return Future.value(
        const Err(
          ValidationFailure('The tasks were not downloaded from Drive.'),
        ),
      );
    }
    return _download(link, onProgress: onProgress);
  }
}
