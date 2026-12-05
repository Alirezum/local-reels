import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/dashboard/dashboard_controller.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _item(String id, {String album = 'DCIM/Camera'}) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: '$id.mp4',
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

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late MediaRepository media;
  late WatchRepository watch;

  final now = DateTime(2026, 12, 3, 12);

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
    watch = WatchRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<DashboardController> build({int rangeDays = 30}) async {
    final controller = DashboardController(
      mediaRepository: media,
      watchRepository: watch,
      clock: FakeClock(now.millisecondsSinceEpoch),
      rangeDays: rangeDays,
    );
    await controller.load();
    return controller;
  }

  test('loads empty history with zero-filled activity', () async {
    final controller = await build();
    expect(controller.loading, isFalse);
    expect(controller.error, isNull);
    expect(controller.stats, isNotNull);
    expect(controller.stats!.hasHistory, isFalse);
    expect(controller.activity, hasLength(30));
    expect(controller.stats!.top, isEmpty);
    expect(controller.stats!.folders, isEmpty);
  });

  test('exposes summary, top, and range-scoped folders', () async {
    await media.upsertAll([
      _item('a'),
      _item('b', album: 'Pictures/Screenshots'),
      _item('c', album: 'DCIM/Screenshots'),
    ]);
    await watch.append(
      WatchEvent(
        assetId: 'a',
        startedAt: 0,
        endedAt: 5000,
        watchedMs: 5000,
        recordedAt: DateTime(2026, 12, 1, 10).millisecondsSinceEpoch,
      ),
    );
    await watch.append(
      WatchEvent(
        assetId: 'b',
        startedAt: 0,
        endedAt: 7000,
        watchedMs: 7000,
        recordedAt: DateTime(2026, 12, 2, 10).millisecondsSinceEpoch,
      ),
    );
    await watch.append(
      WatchEvent(
        assetId: 'c',
        startedAt: 0,
        endedAt: 3000,
        watchedMs: 3000,
        recordedAt: DateTime(2025, 1, 1, 10).millisecondsSinceEpoch,
      ),
    );

    final controller = await build(rangeDays: 7);
    final stats = controller.stats!;
    expect(stats.summary.totalWatchedMs, 15000);
    expect(stats.summary.totalViews, 3);
    expect(stats.summary.distinctItems, 3);
    expect(stats.top.map((item) => item.assetId), ['b', 'a', 'c']);
    expect(stats.folders.map((row) => row.folder), ['Pictures', 'DCIM']);
    expect(controller.activity, hasLength(7));
  });

  test('range changes reload activity but keep the all-time summary', () async {
    await watch.append(
      WatchEvent(
        assetId: 'a',
        startedAt: 0,
        endedAt: 5000,
        watchedMs: 5000,
        recordedAt: DateTime(2026, 11, 1, 10).millisecondsSinceEpoch,
      ),
    );
    final controller = await build(rangeDays: 7);
    final before = controller.stats!.summary.totalWatchedMs;

    await controller.setRange(90);
    expect(controller.rangeDays, 90);
    expect(controller.activity, hasLength(90));
    expect(controller.stats!.summary.totalWatchedMs, before);

    await controller.setRange(7);
    expect(controller.activity, hasLength(7));
  });

  test('grouping switches daily and weekly without reloading data', () async {
    final controller = await build(rangeDays: 30);
    expect(controller.activity, hasLength(30));
    controller.setGrouping(DashboardGrouping.weekly);
    expect(controller.grouping, DashboardGrouping.weekly);
    expect(controller.activity.length, lessThan(30));
    expect(
      controller.activity.fold<int>(0, (sum, row) => sum + row.watchedMs),
      0,
    );
  });

  test('unknown ranges are ignored', () async {
    final controller = await build(rangeDays: 30);
    await controller.setRange(14);
    expect(controller.rangeDays, 30);
  });
}
