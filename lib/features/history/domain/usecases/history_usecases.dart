import '../../../../core/error/api_result.dart';
import '../entities/history_entry.dart';
import '../repositories/history_repository.dart';

class GetHistory {
  final HistoryRepository _repository;
  const GetHistory(this._repository);

  Future<ApiResult<List<HistoryEntry>>> call([
    HistoryFilter filter = HistoryFilter.none,
  ]) => _repository.getAll(filter: filter);
}

class DeleteHistoryEntry {
  final HistoryRepository _repository;
  const DeleteHistoryEntry(this._repository);

  Future<ApiResult<void>> call(int id) => _repository.delete(id);
}

class RestoreHistoryEntry {
  final HistoryRepository _repository;
  const RestoreHistoryEntry(this._repository);

  Future<ApiResult<void>> call(HistoryEntry entry) =>
      _repository.restore(entry);
}

class ExportHistoryCsv {
  final HistoryRepository _repository;
  const ExportHistoryCsv(this._repository);

  Future<ApiResult<void>> call() => _repository.exportCsv();
}

/// For one group: relative path → most recent send date. Used for the
/// "Sent ✓" badges in the task picker.
class GetSentFilesForGroup {
  final HistoryRepository _repository;
  const GetSentFilesForGroup(this._repository);

  Future<ApiResult<Map<String, DateTime>>> call(String groupKey) async {
    final result = await _repository.getAll(
      filter: HistoryFilter(groupKey: groupKey),
    );
    return switch (result) {
      Success(:final data) => Success({
        // Newest first, so keep the first date seen per path.
        for (final e in data.reversed) e.relativePath: e.sentAt,
      }),
      Err(:final failure) => Err(failure),
    };
  }
}
