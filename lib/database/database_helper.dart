import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper({this.name = 'local_data_sync.db'});
  final String name;
  Future<Database>? _opening;

  Future<Database> get database => _opening ??= _open();

  Future<Database> _open() async {
    try {
      return await openDatabase(
        name,
        version: 2,
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute('ALTER TABLE visits ADD COLUMN photo_path TEXT');
          }
        },
        onCreate: (db, version) async {
          await db.execute('''
          CREATE TABLE visits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            shop_name TEXT NOT NULL,
            outcome TEXT NOT NULL,
            note TEXT,
            photo_path TEXT,
            created_at INTEGER NOT NULL,
            sync_status TEXT NOT NULL DEFAULT 'pending'
              CHECK(sync_status IN ('pending', 'failed', 'synced')),
            retry_count INTEGER NOT NULL DEFAULT 0,
            synced_at INTEGER
          )
        ''');
          await db.execute('CREATE INDEX visits_by_date ON visits(created_at)');
        },
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  Future<void> close() async {
    final db = await _opening;
    _opening = null;
    await db?.close();
  }
}
