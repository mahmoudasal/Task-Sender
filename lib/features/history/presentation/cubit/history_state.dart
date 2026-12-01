import '../../domain/entities/history_entry.dart';

sealed class HistoryState {
  const HistoryState();
}

class HistoryLoading extends HistoryState {
  const HistoryLoading();
}

class HistoryError extends HistoryState {
  final String message;
  const HistoryError(this.message);
}

class HistoryLoaded extends HistoryState {
  /// Entries matching [filter], newest first.
  final List<HistoryEntry> entries;

  /// Filter options, taken from all entries.
  final List<String> groupKeys;
  final List<String> courses;
  final HistoryFilter filter;

  const HistoryLoaded({
    required this.entries,
    required this.groupKeys,
    required this.courses,
    required this.filter,
  });
}
