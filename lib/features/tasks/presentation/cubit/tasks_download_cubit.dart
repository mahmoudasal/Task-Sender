import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../../settings/domain/entities/app_settings.dart';
import '../../domain/entities/tasks_progress.dart';
import '../../domain/usecases/drive_tasks_usecases.dart';
import 'tasks_download_state.dart';

class TasksDownloadCubit extends Cubit<TasksDownloadState> {
  final DownloadTasksFromDrive _download;
  final UpdateTasksFromDrive _update;

  TasksDownloadCubit(this._download, this._update)
    : super(const TasksDownloadIdle());

  /// Downloads from a new Drive [link], or re-downloads from the saved
  /// link when [link] is null.
  Future<void> start([String? link]) async {
    if (state is TasksDownloadInProgress) return;
    emit(const TasksDownloadInProgress());
    final result = link == null
        ? await _update(onProgress: _onProgress)
        : await _download(link, onProgress: _onProgress);
    if (isClosed) return;
    switch (result) {
      case Success<TasksFolder>(:final data):
        emit(TasksDownloadDone(data.name));
      case Err<TasksFolder>(:final failure):
        emit(TasksDownloadFailed(failureMessage(failure)));
    }
  }

  void _onProgress(TasksProgress progress) {
    if (!isClosed) emit(TasksDownloadInProgress(progress));
  }
}
