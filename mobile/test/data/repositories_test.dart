import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/feed_filter.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/services/discovery/selection.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _item(
  String id, {
  String sourceId = 'all',
  int modifiedAt = 1,
  int seenAt = 100,
  bool hidden = false,
  bool broken = false,
  MediaType type = MediaType.video,
}) {
  return MediaItem(
    assetId: id,
    sourceId: sourceId,
    displayName: '$id.mp4',
    albumPath: 'Camera',
    mediaType: type,
    durationMs: type == MediaType.video ? 15000 : 0,
    width: 1080,
    height: 1920,
    modifiedAt: modifiedAt,
    firstSeenAt: seenAt,
    lastSeenAt: seenAt,
    hidden: hidden,
    broken: broken,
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
    settings = SettingsStore(db, clock: FakeClock(5000));
  });

  tearDown(() async {
    await db.close();
  });

  group('MediaRepository', () {
    test('upserts items and returns eligible rows', () async {
      await media.upsertAll([_item('a'), _item('b'), _item('c', hidden: true)]);
      final eligible = await media.eligible('all');
      expect(eligible.map((item) => item.assetId), ['a', 'b']);
      expect(await media.countEligible('all'), 2);
    });

    test('preserves favorite and hidden flags on rescan', () async {
      await media.upsertAll([_item('a')]);
      await media.setFavorite('a', true);
      await media.setHidden('a', true);
      await media.upsertAll([_item('a', modifiedAt: 1, seenAt: 200)]);

      final item = await media.byId('a');
      expect(item!.favorite, isTrue);
      expect(item.hidden, isTrue);
      expect(item.available, isTrue);
    });

    test('broken items reset only when the media changes', () async {
      await media.upsertAll([_item('a', modifiedAt: 10)]);
      await media.markBroken('a', 'decode failed');
      expect((await media.byId('a'))!.broken, isTrue);
      expect((await media.eligible('all')), isEmpty);

      await media.upsertAll([_item('a', modifiedAt: 10, seenAt: 200)]);
      expect((await media.byId('a'))!.broken, isTrue);

      await media.upsertAll([_item('a', modifiedAt: 11, seenAt: 300)]);
      final refreshed = await media.byId('a');
      expect(refreshed!.broken, isFalse);
      expect(refreshed.lastError, isNull);
      expect(await media.eligible('all'), hasLength(1));
    });

    test('clears broken flags only for the requested source', () async {
      await media.upsertAll([
        _item('a', sourceId: 'all'),
        _item('other', sourceId: 'album-1'),
      ]);
      await media.markBroken('a', 'decode failed');
      await media.markBroken('other', 'decode failed');

      await media.clearBrokenForSource('all');

      expect((await media.byId('a'))!.broken, isFalse);
      expect((await media.byId('other'))!.broken, isTrue);
    });

    test('marks only unscanned items of the source unavailable', () async {
      await media.upsertAll([
        _item('a', seenAt: 100),
        _item('b', seenAt: 200),
        _item('other', sourceId: 'album-1', seenAt: 100),
      ]);
      await media.markMissingUnavailable(sourceId: 'all', seenBefore: 150);

      expect((await media.byId('a'))!.available, isFalse);
      expect((await media.byId('b'))!.available, isTrue);
      expect((await media.byId('other'))!.available, isTrue);
      expect(await media.eligible('all'), hasLength(1));
    });

    test('lists hidden items across sources', () async {
      await media.upsertAll([
        _item('a', hidden: true),
        _item('b', sourceId: 'album-1', hidden: true),
        _item('c'),
      ]);
      final hidden = await media.hiddenItems();
      expect(hidden.map((item) => item.assetId), ['a', 'b']);
    });

    test('restoring a hidden item makes it eligible again', () async {
      await media.upsertAll([_item('a', hidden: true)]);
      expect(await media.eligible('all'), isEmpty);
      await media.setHidden('a', false);
      expect(await media.eligible('all'), hasLength(1));
    });

    test('allItems includes hidden and unavailable rows for history', () async {
      await media.upsertAll([
        _item('a', seenAt: 100),
        _item('b', hidden: true),
        _item('c'),
      ]);
      await media.markMissingUnavailable(sourceId: 'all', seenBefore: 150);
      final all = await media.allItems();
      expect(all.map((item) => item.assetId), ['a', 'b', 'c']);
      expect(all.first.available, isFalse);
      expect(all[1].hidden, isTrue);
    });
  });

  group('WatchRepository', () {
    test('appends events and derives views per asset', () async {
      for (var i = 0; i < 3; i++) {
        await watch.append(
          WatchEvent(
            assetId: 'a',
            startedAt: i * 5000,
            endedAt: i * 5000 + 5000,
            watchedMs: 5000,
            recordedAt: 5000 + i * 5000,
          ),
        );
      }
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 60000,
          endedAt: 65000,
          watchedMs: 5000,
          recordedAt: 65000,
        ),
      );
      await watch.append(
        WatchEvent(
          assetId: 'b',
          startedAt: 0,
          endedAt: 5000,
          watchedMs: 5000,
          recordedAt: 5000,
        ),
      );

      final stats = await watch.statsByAsset();
      expect(stats['a']!.views, 2);
      expect(stats['a']!.watchedMs, 20000);
      expect(stats['b']!.views, 1);
      expect(await watch.count(), 5);
    });

    test('totals survive a rescan that marks media unavailable', () async {
      await media.upsertAll([_item('a')]);
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 0,
          endedAt: 5000,
          watchedMs: 5000,
          recordedAt: 5000,
        ),
      );
      await media.markMissingUnavailable(sourceId: 'all', seenBefore: 999);
      expect((await media.byId('a'))!.available, isFalse);
      expect((await watch.statsFor('a')).views, 1);
      expect((await watch.statsFor('a')).watchedMs, 5000);
    });

    test('allEvents returns every asset in session order', () async {
      await watch.append(
        WatchEvent(
          assetId: 'b',
          startedAt: 0,
          endedAt: 1000,
          watchedMs: 1000,
          recordedAt: 2000,
        ),
      );
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 0,
          endedAt: 3000,
          watchedMs: 3000,
          recordedAt: 3000,
        ),
      );
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 0,
          endedAt: 1000,
          watchedMs: 1000,
          recordedAt: 1000,
        ),
      );

      final events = await watch.allEvents();
      expect(events.map((event) => event.assetId), ['a', 'a', 'b']);
      expect(events.take(2).map((event) => event.recordedAt), [1000, 3000]);
    });
  });

  group('SettingsStore', () {
    test('defaults to weighted order and muted playback', () async {
      expect(await settings.loadOrder(), FeedOrder.weighted);
      expect(await settings.loadMuted(), isTrue);
      expect(await settings.loadSource(), isNull);
    });

    test('round-trips a media source', () async {
      const source = MediaSource(
        kind: SourceKind.album,
        platformId: 'album-42',
        displayName: 'Camera',
        permissionScope: PermissionScope.limited,
        lastIndexedAt: 1234,
      );
      await settings.saveSource(source);

      final loaded = await settings.loadSource();
      expect(loaded!.kind, SourceKind.album);
      expect(loaded.platformId, 'album-42');
      expect(loaded.displayName, 'Camera');
      expect(loaded.permissionScope, PermissionScope.limited);
      expect(loaded.lastIndexedAt, 1234);

      await settings.clearSource();
      expect(await settings.loadSource(), isNull);
    });

    test('persists feed order and mute preference', () async {
      await settings.saveOrder(FeedOrder.random);
      await settings.saveMuted(false);
      expect(await settings.loadOrder(), FeedOrder.random);
      expect(await settings.loadMuted(), isFalse);
    });

    test('round-trips a folder source', () async {
      final source = MediaSource.folder(
        platformId: 'DCIM',
        displayName: 'DCIM',
        permissionScope: PermissionScope.full,
      );
      await settings.saveSource(source);

      final loaded = await settings.loadSource();
      expect(loaded!.kind, SourceKind.folder);
      expect(loaded.isFolder, isTrue);
      expect(loaded.platformId, 'DCIM');
      expect(loaded.displayName, 'DCIM');
      expect(loaded.kindLabel, 'Folder');
    });

    test('persists folder and favorites filters', () async {
      expect((await settings.loadFilter()).isActive, isFalse);

      await settings.saveFolders({'Pictures', 'DCIM'});
      await settings.saveFavoritesOnly(true);
      final filter = await settings.loadFilter();
      expect(filter.folders, {'Pictures', 'DCIM'});
      expect(filter.favoritesOnly, isTrue);

      await settings.saveFilter(FeedFilter.none);
      expect((await settings.loadFilter()).isActive, isFalse);
    });

    test('malformed folder settings load as an empty set', () async {
      await db.db.insert('settings', {
        'key': 'feed.folders',
        'value': 'not-json',
        'updated_at': 1,
      });
      expect(await settings.loadFolders(), isEmpty);
      expect(await settings.loadFavoritesOnly(), isFalse);
    });

    test('batch setup defaults are 10/all and survive clamping', () async {
      expect(await settings.loadBatchSize(), 10);
      expect(await settings.loadBatchFolder(), isNull);

      await settings.saveBatchSetup(size: 0, folder: '  DCIM  ');
      expect(await settings.loadBatchSize(), 1);
      expect(await settings.loadBatchFolder(), 'DCIM');

      await settings.saveBatchSetup(size: 900, folder: '   ');
      expect(await settings.loadBatchSize(), 500);
      expect(await settings.loadBatchFolder(), isNull);
    });
  });
}
