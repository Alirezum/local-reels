import 'dart:convert';

import '../../core/folder_paths.dart';
import '../db/app_database.dart';
import 'daily_batch.dart';

/// Reads and writes date-keyed daily batches.
///
/// Batches never reference media rows with a foreign key: they deliberately
/// survive rescans and temporarily missing files. Rendering filters the stored
/// IDs against whichever media is currently eligible.
class BatchRepository {
  BatchRepository(this._db);

  final AppDatabase _db;

  Future<DailyBatch?> forDate(String date) async {
    final rows = await _db.db.query(
      'daily_batches',
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    return rows.isEmpty ? null : DailyBatch.fromRow(rows.first);
  }

  Future<DailyBatch?> previousBefore(String date) async {
    final rows = await _db.db.query(
      'daily_batches',
      where: 'date < ?',
      whereArgs: [date],
      orderBy: 'date DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : DailyBatch.fromRow(rows.first);
  }

  /// Inserts or updates a batch while preserving its original [createdAt].
  ///
  /// Insert-or-ignore plus update is used instead of UPSERT because Android 10's
  /// bundled SQLite predates `ON CONFLICT DO UPDATE`.
  Future<DailyBatch> save({
    required String date,
    required int size,
    String? folder,
    required List<String> assetIds,
    required int createdAt,
  }) async {
    if (size < 1 || size > 500) {
      throw ArgumentError.value(size, 'size', 'must be between 1 and 500');
    }
    final normalizedFolder = _normalizeFolder(folder);
    final ids = _uniqueIds(assetIds);
    var storedCreatedAt = createdAt;
    await _db.db.transaction((txn) async {
      final existing = await txn.query(
        'daily_batches',
        columns: ['created_at'],
        where: 'date = ?',
        whereArgs: [date],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        storedCreatedAt = (existing.first['created_at'] as int?) ?? createdAt;
      }
      final row = {
        'date': date,
        'size': size,
        'folder': normalizedFolder,
        'asset_ids': jsonEncode(ids),
        'created_at': storedCreatedAt,
      };
      await txn.rawInsert(
        'INSERT OR IGNORE INTO daily_batches '
        '(date, size, folder, asset_ids, created_at) VALUES (?, ?, ?, ?, ?)',
        [
          row['date'],
          row['size'],
          row['folder'],
          row['asset_ids'],
          row['created_at'],
        ],
      );
      await txn.update(
        'daily_batches',
        {
          'size': size,
          'folder': normalizedFolder,
          'asset_ids': row['asset_ids'],
        },
        where: 'date = ?',
        whereArgs: [date],
      );
    });
    return DailyBatch(
      date: date,
      size: size,
      folder: normalizedFolder,
      assetIds: ids,
      createdAt: storedCreatedAt,
    );
  }

  static String? _normalizeFolder(String? folder) {
    final normalized = normalizeAlbumPath(folder ?? '');
    return normalized.isEmpty ? null : normalized;
  }

  static List<String> _uniqueIds(List<String> values) {
    final ids = <String>[];
    final seen = <String>{};
    for (final value in values) {
      if (value.isEmpty || !seen.add(value)) {
        continue;
      }
      ids.add(value);
    }
    return ids;
  }
}
