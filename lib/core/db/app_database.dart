import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the app's SQLite database and owns its schema.
abstract final class AppDatabase {
  static const fileName = 'task_sender.db';
  static const version = 1;

  static const historyTable = 'history';

  /// [factory] and [path] are overridable for tests (sqflite_common_ffi,
  /// `inMemoryDatabasePath`).
  static Future<Database> open({DatabaseFactory? factory, String? path}) async {
    final dbFactory = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await dbFactory.getDatabasesPath(), fileName);
    return dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(version: version, onCreate: _onCreate),
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $historyTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        group_key TEXT NOT NULL,
        course TEXT NOT NULL,
        level TEXT NOT NULL,
        session_file TEXT NOT NULL,
        relative_path TEXT NOT NULL,
        caption TEXT NOT NULL,
        sent_at INTEGER NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX idx_history_group ON $historyTable (group_key, sent_at)',
    );
  }
}
