import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/services/watch/watch_sessions.dart';

WatchEvent _event({
  int? id,
  String assetId = 'asset-1',
  required int recordedAt,
  int watchedMs = 5000,
}) {
  return WatchEvent(
    id: id,
    assetId: assetId,
    startedAt: recordedAt - watchedMs,
    endedAt: recordedAt,
    watchedMs: watchedMs,
    recordedAt: recordedAt,
  );
}

void main() {
  test('no events means no views and no watched time', () {
    final stats = deriveWatchStats(const []);
    expect(stats.views, 0);
    expect(stats.watchedMs, 0);
  });

  test('one event is one view', () {
    final stats = deriveWatchStats([_event(recordedAt: 5000)]);
    expect(stats.views, 1);
    expect(stats.watchedMs, 5000);
  });

  test('continuous five-second flushes are one view', () {
    final stats = deriveWatchStats([
      _event(id: 1, recordedAt: 5000),
      _event(id: 2, recordedAt: 10000),
      _event(id: 3, recordedAt: 15000),
      _event(id: 4, recordedAt: 20000),
    ]);
    expect(stats.views, 1);
    expect(stats.watchedMs, 20000);
  });

  test('29,999 ms gap stays in the same view', () {
    final stats = deriveWatchStats([
      _event(id: 1, recordedAt: 5000),
      _event(id: 2, recordedAt: 34999),
    ]);
    expect(stats.views, 1);
  });

  test('30,000 ms gap starts a new view', () {
    final stats = deriveWatchStats([
      _event(id: 1, recordedAt: 5000),
      _event(id: 2, recordedAt: 35000),
    ]);
    expect(stats.views, 2);
  });

  test('three separated events are three views', () {
    final stats = deriveWatchStats([
      _event(id: 1, recordedAt: 5000),
      _event(id: 2, recordedAt: 35000),
      _event(id: 3, recordedAt: 65000),
    ]);
    expect(stats.views, 3);
  });

  test('sorts by recorded_at and id regardless of input order', () {
    final stats = deriveWatchStats([
      _event(id: 3, recordedAt: 65000),
      _event(id: 1, recordedAt: 5000),
      _event(id: 2, recordedAt: 35000),
    ]);
    expect(stats.views, 3);
    expect(stats.watchedMs, 15000);
  });

  test('ignores zero-duration events', () {
    final stats = deriveWatchStats([
      _event(id: 1, recordedAt: 5000, watchedMs: 0),
      _event(id: 2, recordedAt: 10000),
    ]);
    expect(stats.views, 1);
    expect(stats.watchedMs, 5000);
  });
}
