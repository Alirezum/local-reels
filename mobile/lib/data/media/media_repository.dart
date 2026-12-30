import 'package:sqflite/sqflite.dart';

import '../db/app_database.dart';
import 'media_item.dart';

/// Reads and writes the local media index.
///
/// Upserts preserve favorite/hidden/first-seen state. Missing items are only
/// marked unavailable after a complete scan, and rows are never hard-deleted.
class MediaRepository {
  MediaRepository(this._db);

  final AppDatabase _db;

  // `INSERT OR IGNORE` + `UPDATE` instead of `ON CONFLICT DO UPDATE` so the
  // app works on Android 10, whose bundled SQLite predates UPSERT (3.24).
  static const String _insertSql = '''
    INSERT OR IGNORE INTO media_items (
      asset_id, source_id, display_name, album_path, media_type,
      duration_ms, width, height, modified_at, favorite, hidden, broken,
      available, first_seen_at, last_seen_at, last_error
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
  ''';

  static const String _updateSql = '''
    UPDATE media_items SET
      source_id = ?,
      display_name = ?,
      album_path = ?,
      media_type = ?,
      duration_ms = ?,
      width = ?,
      height = ?,
      available = ?,
      last_seen_at = ?,
      broken = CASE WHEN modified_at != ? THEN 0 ELSE broken END,
      last_error = CASE WHEN modified_at != ? THEN NULL ELSE last_error END,
      modified_at = ?
    WHERE asset_id = ?
  ''';

  Future<void> upsertAll(List<MediaItem> items) async {
    if (items.isEmpty) {
      return;
    }
    await _db.db.transaction((txn) async {
      final batch = txn.batch();
      for (final item in items) {
        final row = item.toRow();
        batch.rawInsert(_insertSql, [
          row['asset_id'],
          row['source_id'],
          row['display_name'],
          row['album_path'],
          row['media_type'],
          row['duration_ms'],
          row['width'],
          row['height'],
          row['modified_at'],
          row['favorite'],
          row['hidden'],
          row['broken'],
          row['available'],
          row['first_seen_at'],
          row['last_seen_at'],
          row['last_error'],
        ]);
        batch.rawUpdate(_updateSql, [
          row['source_id'],
          row['display_name'],
          row['album_path'],
          row['media_type'],
          row['duration_ms'],
          row['width'],
          row['height'],
          row['available'],
          row['last_seen_at'],
          row['modified_at'],
          row['modified_at'],
          row['modified_at'],
          row['asset_id'],
        ]);
      }
      await batch.commit(noResult: true);
    });
  }

  Future<void> markMissingUnavailable({
    required String sourceId,
    required int seenBefore,
  }) async {
    await _db.db.update(
      'media_items',
      {'available': 0},
      where: 'source_id = ? AND last_seen_at < ?',
      whereArgs: [sourceId, seenBefore],
    );
  }

  Future<List<MediaItem>> eligible(String sourceId) async {
    final rows = await _db.db.query(
      'media_items',
      where: 'source_id = ? AND available = 1 AND hidden = 0 AND broken = 0',
      whereArgs: [sourceId],
      orderBy: 'display_name COLLATE NOCASE ASC',
    );
    return rows.map(MediaItem.fromRow).toList();
  }

  /// Every indexed row, including hidden or unavailable media, so dashboard
  /// history keeps the original display name and folder.
  Future<List<MediaItem>> allItems() async {
    final rows = await _db.db.query(
      'media_items',
      orderBy: 'display_name COLLATE NOCASE ASC',
    );
    return rows.map(MediaItem.fromRow).toList();
  }

  Future<List<MediaItem>> hiddenItems() async {
    final rows = await _db.db.query(
      'media_items',
      where: 'hidden = 1',
      orderBy: 'display_name COLLATE NOCASE ASC',
    );
    return rows.map(MediaItem.fromRow).toList();
  }

  Future<int> countEligible(String sourceId) async {
    final result = await _db.db.rawQuery(
      'SELECT COUNT(*) FROM media_items '
      'WHERE source_id = ? AND available = 1 AND hidden = 0 AND broken = 0',
      [sourceId],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<MediaItem?> byId(String assetId) async {
    final rows = await _db.db.query(
      'media_items',
      where: 'asset_id = ?',
      whereArgs: [assetId],
      limit: 1,
    );
    return rows.isEmpty ? null : MediaItem.fromRow(rows.first);
  }

  Future<void> setFavorite(String assetId, bool favorite) async {
    await _db.db.update(
      'media_items',
      {'favorite': favorite ? 1 : 0},
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  Future<void> setHidden(String assetId, bool hidden) async {
    await _db.db.update(
      'media_items',
      {'hidden': hidden ? 1 : 0},
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  Future<void> markBroken(String assetId, String reason) async {
    await _db.db.update(
      'media_items',
      {'broken': 1, 'last_error': reason},
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  Future<void> clearBroken(String assetId) async {
    await _db.db.update(
      'media_items',
      {'broken': 0, 'last_error': null},
      where: 'asset_id = ?',
      whereArgs: [assetId],
    );
  }

  /// Clears broken flags for a source after a complete successful scan.
  ///
  /// An interrupted scan must not call this, so items that failed previously
  /// are retried once after a full rescan rather than on every partial pass.
  Future<void> clearBrokenForSource(String sourceId) async {
    await _db.db.update(
      'media_items',
      {'broken': 0, 'last_error': null},
      where: 'source_id = ?',
      whereArgs: [sourceId],
    );
  }
}
