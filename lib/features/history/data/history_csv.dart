import '../../schedule/domain/entities/group.dart';
import '../domain/entities/history_entry.dart';

/// Builds an RFC 4180 CSV (CRLF line endings, quoted fields, UTF-8 BOM so
/// Excel shows Arabic and emoji correctly).
String buildHistoryCsv(List<HistoryEntry> entries) {
  final buffer = StringBuffer('﻿');
  void row(List<String> cells) {
    buffer
      ..write(cells.map(_escape).join(','))
      ..write('\r\n');
  }

  row(const [
    'id',
    'group',
    'course',
    'level',
    'session',
    'relative_path',
    'caption',
    'sent_at',
  ]);
  for (final e in entries) {
    row([
      '${e.id ?? ''}',
      GroupKey.describe(e.groupKey),
      e.course,
      e.level,
      e.sessionFile,
      e.relativePath,
      e.caption,
      e.sentAt.toIso8601String(),
    ]);
  }
  return buffer.toString();
}

String _escape(String value) {
  // Neutralise spreadsheet formula injection.
  final safe = RegExp(r'^[=+\-@\t\r]').hasMatch(value) ? "'$value" : value;
  if (RegExp(r'[",\r\n]').hasMatch(safe)) {
    return '"${safe.replaceAll('"', '""')}"';
  }
  return safe;
}
