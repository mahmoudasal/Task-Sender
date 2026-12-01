import '../../domain/entities/tasks_progress.dart';

sealed class TasksDownloadState {
  const TasksDownloadState();
}

class TasksDownloadIdle extends TasksDownloadState {
  const TasksDownloadIdle();
}

class TasksDownloadInProgress extends TasksDownloadState {
  /// Null until the first progress report arrives.
  final TasksProgress? progress;
  const TasksDownloadInProgress([this.progress]);

  /// 0..1 when the total is known, otherwise null (indeterminate).
  double? get fraction => switch (progress) {
    FolderDownloadProgress(:final filesDone, :final filesTotal)
        when filesTotal > 0 =>
      filesDone / filesTotal,
    ZipDownloadProgress(:final receivedBytes, totalBytes: final int total)
        when total > 0 =>
      receivedBytes / total,
    _ => null,
  };
}

class TasksDownloadDone extends TasksDownloadState {
  final String folderName;
  const TasksDownloadDone(this.folderName);
}

class TasksDownloadFailed extends TasksDownloadState {
  final String message;
  const TasksDownloadFailed(this.message);
}
