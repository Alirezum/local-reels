import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/services/watch/watch_sessions.dart';
import 'package:local_reels/services/watch/watch_tracker.dart';

import '../support/fake_clock.dart';

void main() {
  late FakeClock clock;
  late List<WatchEvent> events;
  late WatchTracker tracker;

  setUp(() {
    clock = FakeClock(1000000);
    events = [];
    tracker = WatchTracker(
      clock: clock,
      onEvent: (event) async => events.add(event),
    );
  });

  Future<void> runFor(int totalMs) async {
    var elapsed = 0;
    while (elapsed < totalMs) {
      final step = totalMs - elapsed < 1000 ? totalMs - elapsed : 1000;
      clock.advance(step);
      elapsed += step;
      await tracker.tick();
    }
  }

  test('does not accrue before playback starts', () async {
    await runFor(10000);
    expect(events, isEmpty);
  });

  test('flushes every five seconds while playing', () async {
    await tracker.start('asset-1');
    await runFor(15000);

    expect(events, hasLength(3));
    expect(events.map((event) => event.watchedMs), [5000, 5000, 5000]);
    expect(events.map((event) => event.recordedAt), [
      1005000,
      1010000,
      1015000,
    ]);
    expect(events.every((event) => event.assetId == 'asset-1'), isTrue);
    expect(events.every((event) => event.endedAt >= event.startedAt), isTrue);

    final stats = deriveWatchStats(events);
    expect(stats.views, 1);
    expect(stats.watchedMs, 15000);
  });

  test('pause flushes the remainder and stops accrual', () async {
    await tracker.start('asset-1');
    await runFor(7500);
    await tracker.pause();
    expect(events, hasLength(2));
    expect(events[1].watchedMs, 2500);

    await runFor(60000);
    expect(events, hasLength(2));
  });

  test('resuming after a long pause starts a new derived view', () async {
    await tracker.start('asset-1');
    await runFor(5000);
    await tracker.pause();
    await runFor(30000);
    await tracker.start('asset-1');
    await runFor(5000);
    await tracker.pause();

    final stats = deriveWatchStats(events);
    expect(stats.views, 2);
    expect(stats.watchedMs, 10000);
  });

  test('switching assets flushes the outgoing interval first', () async {
    await tracker.start('asset-1');
    await runFor(3000);
    await tracker.start('asset-2');
    expect(events, hasLength(1));
    expect(events.single.assetId, 'asset-1');
    expect(events.single.watchedMs, 3000);

    await runFor(5000);
    expect(events, hasLength(2));
    expect(events.last.assetId, 'asset-2');
    expect(events.last.watchedMs, 5000);
  });

  test('does not emit a zero-duration event', () async {
    await tracker.start('asset-1');
    await tracker.pause();
    expect(events, isEmpty);
  });

  test('clamps one event to one hour', () async {
    await tracker.start('asset-1');
    clock.advance(3700000);
    await tracker.tick();
    expect(events, hasLength(1));
    expect(events.single.watchedMs, 3600000);
  });
}
