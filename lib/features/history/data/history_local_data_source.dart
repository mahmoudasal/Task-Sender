import 'package:sqflite/sqflite.dart';

import '../../../core/db/app_database.dart';
import '../domain/entities/history_entry.dart';

class HistoryLocalDataSource {
  final Database _db;
  const HistoryLocalDataSource(this._db);

  static const _table = AppDatabase.historyTable;

  Future<int> insert(HistoryEntry e) => _db.insert(_table, _toRow(e));

  Future<void> insertWithId(HistoryEntry e) => _db.insert(_table, {
    'id': e.id,
    ..._toRow(e),
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<List<HistoryEntry>> query({String? groupKey, String? course}) async {
    final where = <String>[];
    final args = <Object>[];
    if (groupKey != null) {
      where.add('group_key = ?');
      args.add(groupKey);
    }
    if (course != null) {
      where.add('course = ?');
      args.add(course);
    }
    final rows = await _db.query(
      _table,
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'sent_at DESC, id DESC',
    );
    return rows.map(_fromRow).toList();
  }

  Future<List<HistoryEntry>> latestPerGroup() async {
    final rows = await _db.rawQuery('''
      SELECT h.* FROM $_table h
      WHERE h.id = (
        SELECT h2.id FROM $_table h2
        WHERE h2.group_key = h.group_key
        ORDER BY h2.sent_at DESC, h2.id DESC LIMIT 1
      )
    ''');
    return rows.map(_fromRow).toList();
  }

  Future<int> delete(int id) =>
      _db.delete(_table, where: 'id = ?', whereArgs: [id]);

  static Map<String, Object?> _toRow(HistoryEntry e) => {
    'group_key': e.groupKey,
    'course': e.course,
    'level': e.level,
    'session_file': e.sessionFile,
    'relative_path': e.relativePath,
    'caption': e.caption,
    'sent_at': e.sentAt.millisecondsSinceEpoch,
  };

  static HistoryEntry _fromRow(Map<String, Object?> r) => HistoryEntry(
    id: r['id']! as int,
    groupKey: r['group_key']! as String,
    course: r['course']! as String,
    level: r['level']! as String,
    sessionFile: r['session_file']! as String,
    relativePath: r['relative_path']! as String,
    caption: r['caption']! as String,
    sentAt: DateTime.fromMillisecondsSinceEpoch(r['sent_at']! as int),
  );
}
