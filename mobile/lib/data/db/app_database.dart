import 'package:sqflite/sqflite.dart';

/// Owns the on-device SQLite database. The file lives in the app sandbox and
/// is never deleted as a recovery strategy.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const int schemaVersion = 2;
  static const String fileName = 'local_reels.db';

  static Future<AppDatabase> open({String? path, bool enableWal = true}) async {
    final databasePath = path ?? '${await getDatabasesPath()}/$fileName';
    final database = await openDatabase(
      databasePath,
      version: schemaVersion,
      onConfigure: (db) async {
        if (enableWal) {
          await db.execute('PRAGMA journal_mode = WAL');
        }
      },
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    return AppDatabase._(database);
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE media_items (
        asset_id      TEXT PRIMARY KEY,
        source_id     TEXT NOT NULL,
        display_name  TEXT NOT NULL,
        album_path    TEXT NOT NULL DEFAULT '',
        media_type    TEXT NOT NULL CHECK (media_type IN ('video', 'image')),
        duration_ms   INTEGER NOT NULL DEFAULT 0,
        width         INTEGER NOT NULL DEFAULT 0,
        height        INTEGER NOT NULL DEFAULT 0,
        modified_at   INTEGER NOT NULL DEFAULT 0,
        favorite      INTEGER NOT NULL DEFAULT 0 CHECK (favorite IN (0, 1)),
        hidden        INTEGER NOT NULL DEFAULT 0 CHECK (hidden IN (0, 1)),
        broken        INTEGER NOT NULL DEFAULT 0 CHECK (broken IN (0, 1)),
        available     INTEGER NOT NULL DEFAULT 1 CHECK (available IN (0, 1)),
        first_seen_at INTEGER NOT NULL,
        last_seen_at  INTEGER NOT NULL,
        last_error    TEXT
      )
    ''');
    await db.execute('''
      CREATE INDEX idx_media_source
      ON media_items (source_id, available, hidden, broken)
    ''');
    await db.execute('''
      CREATE TABLE watch_events (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        asset_id    TEXT NOT NULL,
        started_at  INTEGER NOT NULL,
        ended_at    INTEGER NOT NULL,
        watched_ms  INTEGER NOT NULL CHECK (watched_ms BETWEEN 0 AND 3600000),
        recorded_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE INDEX idx_watch_asset
      ON watch_events (asset_id, recorded_at)
    ''');
    await db.execute('''
      CREATE INDEX idx_watch_time
      ON watch_events (recorded_at)
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key        TEXT PRIMARY KEY,
        value      TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await _createDailyBatches(db);
  }

  static Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _createDailyBatches(db);
    }
  }

  static Future<void> _createDailyBatches(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_batches (
        date       TEXT PRIMARY KEY,
        size       INTEGER NOT NULL,
        folder     TEXT,
        asset_ids  TEXT NOT NULL DEFAULT '[]',
        created_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> close() => db.close();
}
