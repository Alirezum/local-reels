import '../db/app_database.dart';
import 'watch_event.dart';
import '../../services/watch/watch_sessions.dart';

/// Append-only watch event store. Totals are derived, never stored as mutable
/// counters, so history survives media removal and upgrades.
class WatchRepository {
  WatchRepository(this._db);

  final AppDatabase _db;

  Future<void> append(WatchEvent event) async {
    await _db.db.insert('watch_events', event.toRow());
  }

  Future<List<WatchEvent>> eventsFor(String assetId) async {
    final rows = await _db.db.query(
      'watch_events',
      where: 'asset_id = ?',
      whereArgs: [assetId],
      orderBy: 'recorded_at ASC, id ASC',
    );
    return rows.map(WatchEvent.fromRow).toList();
  }

  Future<WatchStats> statsFor(String assetId) async {
    return deriveWatchStats(await eventsFor(assetId));
  }

  /// All asset totals in one pass, ordered for deterministic session grouping.
  Future<Map<String, WatchStats>> statsByAsset() async {
    final rows = await _db.db.query(
      'watch_events',
      orderBy: 'asset_id ASC, recorded_at ASC, id ASC',
    );
    final grouped = <String, List<WatchEvent>>{};
    for (final row in rows) {
      final event = WatchEvent.fromRow(row);
      (grouped[event.assetId] ??= <WatchEvent>[]).add(event);
    }
    return {
      for (final entry in grouped.entries)
        entry.key: deriveWatchStats(entry.value),
    };
  }

  /// Every event, ordered for deterministic per-asset session grouping.
  Future<List<WatchEvent>> allEvents() async {
    final rows = await _db.db.query(
      'watch_events',
      orderBy: 'asset_id ASC, recorded_at ASC, id ASC',
    );
    return rows.map(WatchEvent.fromRow).toList();
  }

  Future<int> count() async {
    final result = await _db.db.rawQuery('SELECT COUNT(*) FROM watch_events');
    return (result.first.values.first as int?) ?? 0;
  }
}
