class WatchEvent {
  const WatchEvent({
    this.id,
    required this.assetId,
    required this.startedAt,
    required this.endedAt,
    required this.watchedMs,
    required this.recordedAt,
  });

  final int? id;
  final String assetId;
  final int startedAt;
  final int endedAt;
  final int watchedMs;
  final int recordedAt;

  Map<String, Object?> toRow({bool includeId = false}) {
    return {
      if (includeId && id != null) 'id': id,
      'asset_id': assetId,
      'started_at': startedAt,
      'ended_at': endedAt,
      'watched_ms': watchedMs,
      'recorded_at': recordedAt,
    };
  }

  factory WatchEvent.fromRow(Map<String, Object?> row) {
    return WatchEvent(
      id: row['id'] as int?,
      assetId: row['asset_id']! as String,
      startedAt: row['started_at']! as int,
      endedAt: row['ended_at']! as int,
      watchedMs: row['watched_ms']! as int,
      recordedAt: row['recorded_at']! as int,
    );
  }
}

/// Derived totals for one asset. Views are session starts, never a stored
/// counter.
class WatchStats {
  const WatchStats({required this.views, required this.watchedMs});

  static const zero = WatchStats(views: 0, watchedMs: 0);

  final int views;
  final int watchedMs;

  WatchStats add(WatchStats other) {
    return WatchStats(
      views: views + other.views,
      watchedMs: watchedMs + other.watchedMs,
    );
  }
}
