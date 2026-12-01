import '../../../../core/error/api_result.dart';
import '../entities/history_entry.dart';

abstract interface class HistoryRepository {
  Future<ApiResult<HistoryEntry>> add(HistoryEntry entry);

  /// Newest first.
  Future<ApiResult<List<HistoryEntry>>> getAll({
    HistoryFilter filter = HistoryFilter.none,
  });

  /// Most recent entry per group key.
  Future<ApiResult<Map<String, HistoryEntry>>> latestPerGroup();

  Future<ApiResult<void>> delete(int id);

  /// Re-inserts a deleted entry with its original id (undo).
  Future<ApiResult<void>> restore(HistoryEntry entry);

  /// Writes all history to a CSV file and opens the share sheet.
  Future<ApiResult<void>> exportCsv();
}
