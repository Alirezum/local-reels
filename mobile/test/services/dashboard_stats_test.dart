import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/services/stats/dashboard_stats.dart';

MediaItem _media(String id, {required String name, required String album}) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: name,
    albumPath: album,
    mediaType: MediaType.video,
    durationMs: 10000,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
    firstSeenAt: 1,
    lastSeenAt: 1,
  );
}

WatchEvent _event(String asset, DateTime local, int watchedMs, {int? id}) {
  return WatchEvent(
    id: id,
    assetId: asset,
    startedAt: local.millisecondsSinceEpoch,
    endedAt: local.millisecondsSinceEpoch + watchedMs,
    watchedMs: watchedMs,
    recordedAt: local.millisecondsSinceEpoch,
  );
}

DateTime _at(int year, int month, int day, [int hour = 0, int minute = 0]) =>
    DateTime(year, month, day, hour, minute);

void main() {
  final media = <String, MediaItem>{
    'a': _media('a', name: 'A', album: 'DCIM/Camera'),
    'b': _media('b', name: 'B', album: 'Pictures/Screenshots'),
    'c': _media('c', name: 'C', album: 'DCIM/Screenshots'),
  };

  List<WatchEvent> contractEvents() => [
    _event('a', _at(2026, 11, 28, 10), 5000, id: 1),
    _event(
      'a',
      _at(2026, 11, 28, 10, 0).add(const Duration(seconds: 5)),
      5000,
      id: 2,
    ),
    _event('a', _at(2026, 11, 30, 9), 10000, id: 3),
    _event('b', _at(2026, 12, 3, 11), 15000, id: 4),
    _event(
      'b',
      _at(2026, 12, 3, 11, 0).add(const Duration(milliseconds: 29999)),
      1000,
      id: 5,
    ),
    _event('b', _at(2026, 12, 3, 11, 1), 2000, id: 6),
    _event('c', _at(2026, 11, 20, 10), 7000, id: 7),
    _event('d', _at(2026, 12, 1, 8), 3000, id: 8),
  ];

  group('contract vector', () {
    final stats = buildDashboardStats(
      events: contractEvents(),
      mediaById: media,
      now: _at(2026, 12, 3, 12),
      rangeDays: 7,
    );

    test('summary is all-time', () {
      expect(stats.summary.totalWatchedMs, 48000);
      expect(stats.summary.totalViews, 6);
      expect(stats.summary.distinctItems, 4);
      expect(stats.summary.averageMsPerView, 8000);
    });

    test('daily rows are zero-filled and reflect the 30-second gap', () {
      expect(stats.daily, hasLength(7));
      expect(stats.daily.map((row) => row.day), [
        _at(2026, 11, 27),
        _at(2026, 11, 28),
        _at(2026, 11, 29),
        _at(2026, 11, 30),
        _at(2026, 12, 1),
        _at(2026, 12, 2),
        _at(2026, 12, 3),
      ]);
      expect(stats.daily.map((row) => row.watchedMs), [
        0,
        10000,
        0,
        10000,
        3000,
        0,
        18000,
      ]);
      expect(stats.daily.map((row) => row.views), [0, 1, 0, 1, 1, 0, 2]);
    });

    test('weekly rows group on Monday', () {
      expect(stats.weekly, hasLength(2));
      expect(stats.weekly[0].day, _at(2026, 11, 23));
      expect(stats.weekly[0].watchedMs, 10000);
      expect(stats.weekly[0].views, 1);
      expect(stats.weekly[1].day, _at(2026, 11, 30));
      expect(stats.weekly[1].watchedMs, 31000);
      expect(stats.weekly[1].views, 4);
    });

    test('top list is all-time and ordered by watch time', () {
      expect(stats.top.map((item) => item.assetId), ['a', 'b', 'c', 'd']);
      expect(stats.top.map((item) => item.watchedMs), [
        20000,
        18000,
        7000,
        3000,
      ]);
      expect(stats.top.map((item) => item.views), [2, 2, 1, 1]);
      expect(stats.top.last.displayName, 'd');
    });

    test('folder rows use top-level folders inside the range', () {
      expect(stats.folders.map((row) => row.folder), [
        'DCIM',
        'Pictures',
        '(root)',
      ]);
      expect(stats.folders.map((row) => row.watchedMs), [20000, 18000, 3000]);
      expect(stats.folders.map((row) => row.views), [2, 2, 1]);
    });
  });

  group('session boundaries', () {
    test('29,999 ms is one view and 30,000 ms starts a new one', () {
      final events = [
        _event('a', _at(2026, 12, 1, 10), 5000),
        _event(
          'a',
          _at(2026, 12, 1, 10, 0).add(const Duration(milliseconds: 29999)),
          5000,
        ),
        _event(
          'a',
          _at(2026, 12, 1, 10, 0).add(const Duration(milliseconds: 59999)),
          5000,
        ),
      ];
      final stats = buildDashboardStats(
        events: events,
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 7,
      );
      expect(stats.summary.totalViews, 2);
      expect(stats.summary.averageMsPerView, 7500);
    });

    test('zero-duration events do not start views or totals', () {
      final stats = buildDashboardStats(
        events: [
          _event('a', _at(2026, 12, 1, 10), 0),
          _event('a', _at(2026, 12, 1, 10, 1), 5000),
        ],
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 7,
      );
      expect(stats.summary.totalViews, 1);
      expect(stats.summary.totalWatchedMs, 5000);
    });

    test('session starts use full history even for a short range', () {
      final events = [
        _event('a', _at(2026, 1, 1), 5000),
        _event('a', _at(2026, 12, 1), 5000),
      ];
      final stats = buildDashboardStats(
        events: events,
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 7,
      );
      expect(stats.summary.totalViews, 2);
      expect(stats.daily[4].views, 1);
    });
  });

  group('range and grouping', () {
    test('30 and 90 day ranges zero-fill the requested days', () {
      final month = buildDashboardStats(
        events: const [],
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 30,
      );
      expect(month.daily, hasLength(30));
      expect(month.daily.first.day, _at(2026, 11, 4));
      expect(month.daily.last.day, _at(2026, 12, 3));
      expect(month.weekly, hasLength(5));

      final quarter = buildDashboardStats(
        events: const [],
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 90,
      );
      expect(quarter.daily, hasLength(90));
      expect(quarter.summary.totalWatchedMs, 0);
      expect(quarter.summary.averageMsPerView, 0);
    });

    test('top list is capped and ties sort by name then id', () {
      final events = [
        _event('b', _at(2026, 12, 3), 5000),
        _event('a', _at(2026, 12, 3), 5000),
        _event('c', _at(2026, 12, 3), 1000),
      ];
      final stats = buildDashboardStats(
        events: events,
        mediaById: media,
        now: _at(2026, 12, 3),
        rangeDays: 7,
        topLimit: 2,
      );
      expect(stats.top.map((item) => item.assetId), ['a', 'b']);
    });

    test('folder names normalize trailing separators', () {
      final stats = buildDashboardStats(
        events: [_event('a', _at(2026, 12, 3), 5000)],
        mediaById: {'a': _media('a', name: 'A', album: '/DCIM//Camera/')},
        now: _at(2026, 12, 3),
        rangeDays: 7,
      );
      expect(stats.folders.single.folder, 'DCIM');
    });
  });
}
