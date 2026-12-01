import '../../domain/entities/task_entities.dart';

sealed class TaskPickerState {
  const TaskPickerState();
}

class TaskPickerLoading extends TaskPickerState {
  const TaskPickerLoading();
}

class TaskPickerError extends TaskPickerState {
  final String message;

  /// True when picking the folder again is the fix.
  final bool needsFolder;
  const TaskPickerError(this.message, {this.needsFolder = false});
}

class TaskPickerReady extends TaskPickerState {
  final List<FolderItem> courses;
  final FolderItem? course;

  /// `null` while loading or before a course is chosen.
  final List<FolderItem>? levels;
  final FolderItem? level;

  /// `null` while loading or before a level is chosen.
  final List<FolderItem>? sessions;

  /// Relative path → last date sent to this group.
  final Map<String, DateTime> sentFiles;

  /// Error while listing levels / sessions (shown inline).
  final String? listError;

  /// True when re-picking the tasks folder fixes [listError].
  final bool listErrorNeedsFolder;

  const TaskPickerReady({
    required this.courses,
    this.course,
    this.levels,
    this.level,
    this.sessions,
    this.sentFiles = const {},
    this.listError,
    this.listErrorNeedsFolder = false,
  });

  bool get loadingLevels =>
      course != null && levels == null && listError == null;
  bool get loadingSessions =>
      level != null && sessions == null && listError == null;

  TaskFile taskFor(FolderItem session) =>
      TaskFile(course: course!, level: level!, session: session);
}
