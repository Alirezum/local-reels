import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/feed/feed_controller.dart';
import 'package:local_reels/services/discovery/selection.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _item(String id) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: '$id.mp4',
    albumPath: 'Camera',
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
  late SettingsStore settings;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
    watch = WatchRepository(db);
    settings = SettingsStore(db, clock: FakeClock(1000));
  });

  tearDown(() async {
    await db.close();
  });

  Future<FeedController> build({int seed = 1}) async {
    final controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      watchRepository: watch,
      settings: settings,
      order: FeedOrder.weighted,
      muted: true,
      random: Random(seed),
    );
    await controller.load();
    return controller;
  }

  test('loads every eligible item and exposes the current one', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();

    expect(controller.items, hasLength(3));
    expect(controller.current, isNotNull);
    expect(controller.loading, isFalse);
    expect(controller.error, isNull);
    expect(controller.items.map((item) => item.assetId).toSet(), {
      'a',
      'b',
      'c',
    });
  });

  test('shows the empty state when nothing is eligible', () async {
    final controller = await build();
    expect(controller.items, isEmpty);
    expect(controller.isEmpty, isTrue);
    expect(controller.current, isNull);
  });

  test('favorite toggles immediately and persists', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    expect(controller.current!.favorite, isFalse);

    await controller.toggleFavorite();
    expect(controller.current!.favorite, isTrue);
    expect((await media.byId('a'))!.favorite, isTrue);

    await controller.toggleFavorite();
    expect(controller.current!.favorite, isFalse);
    expect((await media.byId('a'))!.favorite, isFalse);
  });

  test('hiding removes the item from the round and persists', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();
    final hiddenId = controller.current!.assetId;

    await controller.hideActive();
    expect(controller.items, hasLength(2));
    expect(controller.items.any((item) => item.assetId == hiddenId), isFalse);
    expect((await media.byId(hiddenId))!.hidden, isTrue);

    await controller.restoreHidden(hiddenId);
    expect((await media.byId(hiddenId))!.hidden, isFalse);
  });

  test('wrapping to a new round never repeats the last item first', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build(seed: 5);

    var guard = 0;
    String? lastShown;
    while (guard < 20) {
      lastShown = controller.current!.assetId;
      final round = controller.roundId;
      await controller.advance();
      if (controller.roundId != round) {
        expect(controller.current!.assetId, isNot(lastShown));
        break;
      }
      guard++;
    }
    expect(guard, lessThan(20));
  });

  test('order change rebuilds the round and persists', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();
    final currentId = controller.current!.assetId;

    await controller.setOrder(FeedOrder.random);
    expect(controller.order, FeedOrder.random);
    expect(await settings.loadOrder(), FeedOrder.random);
    expect(controller.items, hasLength(3));
    expect(controller.current!.assetId, currentId);
  });

  test('mute preference persists', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    expect(controller.muted, isTrue);
    await controller.toggleMute();
    expect(controller.muted, isFalse);
    expect(await settings.loadMuted(), isFalse);
  });

  test('keyed broken skip removes only the referenced item', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();
    final currentId = controller.current!.assetId;
    final targetId = ['a', 'b', 'c'].firstWhere((id) => id != currentId);

    await controller.markBrokenAndSkip(targetId);

    expect(controller.items.any((item) => item.assetId == targetId), isFalse);
    expect(controller.current!.assetId, currentId);
    expect((await media.byId(targetId))!.broken, isTrue);
    expect((await media.byId(currentId))!.broken, isFalse);
  });

  test('marking a broken item skips it and excludes it later', () async {
    await media.upsertAll([_item('a'), _item('b')]);
    final controller = await build();
    final brokenId = controller.current!.assetId;

    await controller.markBrokenAndSkip();
    expect(controller.items.any((item) => item.assetId == brokenId), isFalse);
    expect((await media.byId(brokenId))!.broken, isTrue);

    await controller.load();
    expect(controller.items.any((item) => item.assetId == brokenId), isFalse);
  });
}
