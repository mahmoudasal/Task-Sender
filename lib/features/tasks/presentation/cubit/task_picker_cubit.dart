import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../../history/domain/usecases/history_usecases.dart';
import '../../../schedule/domain/entities/group.dart';
import '../../domain/entities/task_entities.dart';
import '../../domain/usecases/tasks_usecases.dart';
import 'task_picker_state.dart';

class TaskPickerCubit extends Cubit<TaskPickerState> {
  final GetCourseChoices _getCourses;
  final GetLevels _getLevels;
  final GetSessions _getSessions;
  final RescanTasks _rescan;
  final GetSentFilesForGroup _getSentFiles;

  late Group _group;

  /// Incremented on each selection so stale async results are dropped.
  int _token = 0;

  TaskPickerCubit(
    this._getCourses,
    this._getLevels,
    this._getSessions,
    this._rescan,
    this._getSentFiles,
  ) : super(const TaskPickerLoading());

  Future<void> start(Group group) {
    _group = group;
    return _load();
  }

  Future<void> rescan() {
    _rescan();
    return _load();
  }

  Future<void> _load() async {
    final token = ++_token;
    emit(const TaskPickerLoading());
    final results = await Future.wait([
      _getCourses(_group.course),
      _getSentFiles(_group.key),
    ]);
    if (isClosed || token != _token) return;
    final courses = results[0] as ApiResult<CourseChoices>;
    final sent = (results[1] as ApiResult<Map<String, DateTime>>).dataOrNull;

    switch (courses) {
      case Err(:final failure):
        emit(
          TaskPickerError(
            failureMessage(failure),
            needsFolder: _needsFolder(failure),
          ),
        );
      case Success(:final data):
        emit(
          TaskPickerReady(courses: data.courses, sentFiles: sent ?? const {}),
        );
        final suggested = data.suggestedIndex;
        if (suggested != null) await selectCourse(data.courses[suggested]);
    }
  }

  Future<void> selectCourse(FolderItem course) async {
    final current = state;
    if (current is! TaskPickerReady) return;
    final token = ++_token;
    emit(
      TaskPickerReady(
        courses: current.courses,
        course: course,
        sentFiles: current.sentFiles,
      ),
    );
    final result = await _getLevels(course);
    if (isClosed || token != _token) return;
    if (state case final TaskPickerReady now) {
      emit(
        result.fold(
          (f) => _listFailure(now, f),
          (levels) => _copy(now, levels: levels),
        ),
      );
    }
  }

  Future<void> selectLevel(FolderItem level) async {
    final current = state;
    if (current is! TaskPickerReady) return;
    final token = ++_token;
    emit(
      TaskPickerReady(
        courses: current.courses,
        course: current.course,
        levels: current.levels,
        level: level,
        sentFiles: current.sentFiles,
      ),
    );
    final result = await _getSessions(level);
    if (isClosed || token != _token) return;
    if (state case final TaskPickerReady now) {
      emit(
        result.fold(
          (f) => _listFailure(now, f),
          (sessions) => _copy(now, sessions: sessions),
        ),
      );
    }
  }

  TaskPickerReady _listFailure(TaskPickerReady s, Failure f) => _copy(
    s,
    listError: failureMessage(f),
    listErrorNeedsFolder: _needsFolder(f),
  );

  static bool _needsFolder(Failure f) =>
      f is FolderPermissionFailure || f is FileNotFoundFailure;

  TaskPickerReady _copy(
    TaskPickerReady s, {
    List<FolderItem>? levels,
    List<FolderItem>? sessions,
    Map<String, DateTime>? sentFiles,
    String? listError,
    bool? listErrorNeedsFolder,
  }) {
    return TaskPickerReady(
      courses: s.courses,
      course: s.course,
      levels: levels ?? s.levels,
      level: s.level,
      sessions: sessions ?? s.sessions,
      sentFiles: sentFiles ?? s.sentFiles,
      listError: listError ?? s.listError,
      listErrorNeedsFolder: listErrorNeedsFolder ?? s.listErrorNeedsFolder,
    );
  }
}
