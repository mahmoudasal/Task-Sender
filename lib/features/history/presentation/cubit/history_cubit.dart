import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/api_result.dart';
import '../../../../core/presentation/failure_message.dart';
import '../../domain/entities/history_entry.dart';
import '../../domain/usecases/history_usecases.dart';
import 'history_state.dart';

class HistoryCubit extends Cubit<HistoryState> {
  final GetHistory _getHistory;
  final DeleteHistoryEntry _delete;
  final RestoreHistoryEntry _restore;
  final ExportHistoryCsv _export;

  HistoryFilter _filter = HistoryFilter.none;

  HistoryCubit(this._getHistory, this._delete, this._restore, this._export)
    : super(const HistoryLoading());

  Future<void> load() async {
    final result = await _getHistory();
    if (isClosed) return;
    switch (result) {
      case Err(:final failure):
        emit(HistoryError(failureMessage(failure)));
      case Success(:final data):
        final groupKeys = <String>{for (final e in data) e.groupKey}.toList()
          ..sort();
        final courses = <String>{for (final e in data) e.course}.toList()
          ..sort();
        // Drop a filter whose value no longer exists.
        if ((_filter.groupKey != null &&
                !groupKeys.contains(_filter.groupKey)) ||
            (_filter.course != null && !courses.contains(_filter.course))) {
          _filter = HistoryFilter.none;
        }
        emit(
          HistoryLoaded(
            entries: data.where(_filter.matches).toList(),
            groupKeys: groupKeys,
            courses: courses,
            filter: _filter,
          ),
        );
    }
  }

  Future<void> setFilter(HistoryFilter filter) {
    _filter = filter;
    return load();
  }

  /// Returns an error message, or `null` on success.
  Future<String?> delete(HistoryEntry entry) async {
    final id = entry.id;
    if (id == null) return null;
    final result = await _delete(id);
    await load();
    return result.fold(failureMessage, (_) => null);
  }

  Future<String?> undoDelete(HistoryEntry entry) async {
    final result = await _restore(entry);
    await load();
    return result.fold(failureMessage, (_) => null);
  }

  Future<String?> exportCsv() async {
    final result = await _export();
    return result.fold(failureMessage, (_) => null);
  }
}
