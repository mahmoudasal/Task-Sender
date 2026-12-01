import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/error/api_result.dart';
import '../../../core/error/failure.dart';
import '../domain/entities/history_entry.dart';
import '../domain/repositories/history_repository.dart';
import 'history_csv.dart';
import 'history_local_data_source.dart';

class HistoryRepositoryImpl implements HistoryRepository {
  final HistoryLocalDataSource _local;
  const HistoryRepositoryImpl(this._local);

  @override
  Future<ApiResult<HistoryEntry>> add(HistoryEntry entry) => _guard(
    () async => entry.withId(await _local.insert(entry)),
    'Could not save to history.',
  );

  @override
  Future<ApiResult<List<HistoryEntry>>> getAll({
    HistoryFilter filter = HistoryFilter.none,
  }) => _guard(
    () => _local.query(groupKey: filter.groupKey, course: filter.course),
    'Could not load history.',
  );

  @override
  Future<ApiResult<Map<String, HistoryEntry>>> latestPerGroup() => _guard(
    () async => {for (final e in await _local.latestPerGroup()) e.groupKey: e},
    'Could not load history.',
  );

  @override
  Future<ApiResult<void>> delete(int id) =>
      _guard(() => _local.delete(id), 'Could not delete the entry.');

  @override
  Future<ApiResult<void>> restore(HistoryEntry entry) =>
      _guard(() => _local.insertWithId(entry), 'Could not restore the entry.');

  @override
  Future<ApiResult<void>> exportCsv() => _guard(() async {
    final csv = buildHistoryCsv(await _local.query());
    final dir = await getTemporaryDirectory();
    final file = File(p.join(dir.path, 'task_history.csv'));
    await file.writeAsString(csv, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: 'Task history',
      ),
    );
  }, 'Could not export history.');

  Future<ApiResult<T>> _guard<T>(
    Future<T> Function() action,
    String message,
  ) async {
    try {
      return Success(await action());
    } catch (e) {
      return Err(StorageFailure(message));
    }
  }
}
