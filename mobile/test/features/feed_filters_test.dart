import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/feed_filter.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/feed/feed_controller.dart';
import 'package:local_reels/services/discovery/selection.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _item(
  String id, {
  String album = 'DCIM/Camera',
  bool favorite = false,
}) {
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
    favorite: favorite,
  );
}

class _ScriptedMediaRepository extends MediaRepository {
  _ScriptedMediaRepository(super.db);

  final List<Future<List<MediaItem>> Function()> script = [];

  @override
  Future<List<MediaItem>> eligible(String sourceId) {
    if (script.isNotEmpty) {
      return script.removeAt(0)();
    }
    return super.eligible(sourceId);
  }
}

class _DelayedSettingsStore extends SettingsStore {
  // ignore: use_super_parameters
  _DelayedSettingsStore(AppDatabase db) : super(db, clock: FakeClock(1000));

  final List<FeedFilter> saveCalls = [];
  final List<Completer<void>> gates = [];

  @override
  Future<void> saveFilter(FeedFilter filter) async {
    saveCalls.add(filter);
    final gate = Completer<void>();
    gates.add(gate);
    await gate.future;
    await super.saveFilter(filter);
  }
}

Future<void> _waitFor(bool Function() condition) async {
  for (var i = 0; i < 100; i++) {
    if (condition()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(condition(), isTrue);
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

  Future<FeedController> build({
    FeedFilter? filter,
    int seed = 3,
    bool pruneFilters = false,
  }) async {
    final controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      watchRepository: watch,
      settings: settings,
      order: FeedOrder.weighted,
      muted: true,
      filter: filter ?? FeedFilter.none,
      random: Random(seed),
    );
    await controller.load(pruneFilters: pruneFilters);
    return controller;
  }

  test('counts nested items under their top-level folder', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: 'DCIM/Screenshots'),
      _item('c', album: 'Pictures/Screenshots'),
      _item('d', album: ''),
    ]);
    final controller = await build();

    final options = {
      for (final option in controller.folderOptions) option.name: option.count,
    };
    expect(options, {'DCIM': 2, 'Pictures': 1, '(root)': 1});
    expect(controller.folderOptions.last.name, '(root)');
    final nested = {
      for (final option in controller.folderOptions)
        option.name: option.includesSubfolders,
    };
    expect(nested, {'DCIM': true, 'Pictures': true, '(root)': false});
  });

  test('flat folders do not claim to include subfolders', () async {
    await media.upsertAll([
      _item('a', album: 'Download'),
      _item('b', album: 'DCIM/Camera'),
      _item('c', album: ''),
    ]);
    final controller = await build();

    final nested = {
      for (final option in controller.folderOptions)
        option.name: option.includesSubfolders,
    };
    expect(nested, {'DCIM': true, 'Download': false, '(root)': false});
  });

  test('selecting a folder includes every nested subfolder', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: 'DCIM/Screenshots'),
      _item('c', album: 'Pictures/Screenshots'),
      _item('d', album: 'DCIMX/Camera'),
    ]);
    final controller = await build();

    await controller.toggleFolder('DCIM');
    expect(controller.filter.folders, {'DCIM'});
    expect(controller.items.map((item) => item.assetId).toSet(), {'a', 'b'});
    expect(controller.filteredEmpty, isFalse);
    expect(await settings.loadFolders(), {'DCIM'});
  });

  test('favorites-only combines with folder filters', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera', favorite: true),
      _item('b', album: 'DCIM/Screenshots'),
      _item('c', album: 'Pictures/Screenshots', favorite: true),
    ]);
    final controller = await build(
      filter: const FeedFilter(folders: {'DCIM'}, favoritesOnly: true),
    );

    expect(controller.items.map((item) => item.assetId), ['a']);
    expect(controller.folderOptions.first.count, 2);
  });

  test('persisted filters are restored by a new controller', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera', favorite: true),
      _item('b', album: 'Pictures/Screenshots', favorite: true),
    ]);
    final first = await build();
    await first.toggleFolder('Pictures');
    await first.setFavoritesOnly(true);

    final restored = await settings.loadFilter();
    final second = await build(filter: restored);
    expect(second.filter.folders, {'Pictures'});
    expect(second.filter.favoritesOnly, isTrue);
    expect(second.items.map((item) => item.assetId), ['b']);
  });

  test('empty match is distinct from an empty library', () async {
    await media.upsertAll([_item('a', album: 'DCIM/Camera')]);
    final controller = await build(
      filter: const FeedFilter(folders: {'DCIM'}, favoritesOnly: true),
    );

    expect(controller.items, isEmpty);
    expect(controller.filteredEmpty, isTrue);
    expect(controller.eligibleCount, 1);

    await controller.clearFilters();
    expect(controller.filteredEmpty, isFalse);
    expect(controller.items, hasLength(1));
    expect(await settings.loadFolders(), isEmpty);
    expect(await settings.loadFavoritesOnly(), isFalse);
  });

  test(
    'unknown saved folders are pruned only after a complete index',
    () async {
      await media.upsertAll([_item('a', album: 'DCIM/Camera')]);
      await settings.saveFolders({'Missing', 'DCIM'});

      final partial = await build(filter: await settings.loadFilter());
      expect(partial.filter.folders, {'Missing', 'DCIM'});
      expect(await settings.loadFolders(), {'Missing', 'DCIM'});
      partial.dispose();

      final complete = await build(
        filter: await settings.loadFilter(),
        pruneFilters: true,
      );
      expect(complete.filter.folders, {'DCIM'});
      expect(await settings.loadFolders(), {'DCIM'});
      complete.dispose();
    },
  );

  test('a filter change keeps the active item when it still matches', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera', favorite: true),
      _item('b', album: 'Pictures/Screenshots', favorite: true),
    ]);
    final controller = await build();
    final currentId = controller.current!.assetId;

    await controller.setFavoritesOnly(true);
    expect(controller.current!.assetId, currentId);
  });

  test(
    'unfavoriting under favorites-only advances and can empty the feed',
    () async {
      await media.upsertAll([
        _item('a', album: 'DCIM/Camera', favorite: true),
        _item('b', album: 'Pictures/Screenshots', favorite: true),
        _item('c', album: 'DCIM/Other'),
      ]);
      final controller = await build(
        filter: const FeedFilter(favoritesOnly: true),
      );
      expect(controller.items, hasLength(2));

      await controller.toggleFavorite();
      expect(controller.items, hasLength(1));
      expect(controller.filteredEmpty, isFalse);

      await controller.toggleFavorite();
      expect(controller.items, isEmpty);
      expect(controller.filteredEmpty, isTrue);
    },
  );

  test('order changes preserve active filters', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: 'Pictures/Screenshots'),
    ]);
    final controller = await build(filter: const FeedFilter(folders: {'DCIM'}));

    await controller.setOrder(FeedOrder.random);
    expect(controller.order, FeedOrder.random);
    expect(controller.filter.folders, {'DCIM'});
    expect(controller.items.map((item) => item.assetId), ['a']);
  });

  test('root folder selection only matches media without a folder', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: ''),
    ]);
    final controller = await build(
      filter: const FeedFilter(folders: {'(root)'}),
    );
    expect(controller.items.map((item) => item.assetId), ['b']);
  });

  test('rapid filter taps apply optimistically and persist in order', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: 'Pictures/Screenshots'),
      _item('c', album: 'Other/Clip'),
    ]);
    final delayed = _DelayedSettingsStore(db);
    final controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      watchRepository: watch,
      settings: delayed,
      order: FeedOrder.weighted,
      muted: true,
      random: Random(7),
    );
    await controller.load();

    final first = controller.toggleFolder('DCIM');
    final second = controller.toggleFolder('Pictures');
    expect(controller.filter.folders, {'DCIM', 'Pictures'});

    await _waitFor(() => delayed.saveCalls.isNotEmpty);
    expect(delayed.saveCalls, hasLength(1));
    expect(delayed.saveCalls.first.folders, {'DCIM'});

    delayed.gates.first.complete();
    await _waitFor(() => delayed.saveCalls.length == 2);
    expect(delayed.saveCalls.last.folders, {'DCIM', 'Pictures'});

    delayed.gates.last.complete();
    await Future.wait([first, second]);
    expect(await settings.loadFolders(), {'DCIM', 'Pictures'});
    expect(controller.filter.folders, {'DCIM', 'Pictures'});
    expect(controller.items.map((item) => item.assetId).toSet(), {'a', 'b'});
    controller.dispose();
  });

  test('a stale load cannot publish items or folder metadata', () async {
    final scripted = _ScriptedMediaRepository(db);
    final controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: scripted,
      watchRepository: watch,
      settings: settings,
      order: FeedOrder.weighted,
      muted: true,
      random: Random(11),
    );
    await controller.load();
    final roundBefore = controller.roundId;
    final gate = Completer<void>();
    scripted.script.addAll([
      () async {
        await gate.future;
        return [_item('old', album: 'Old/Camera')];
      },
      () async => [_item('fresh', album: 'Fresh/Camera')],
    ]);

    final stale = controller.load();
    final fresh = controller.load();
    await fresh;
    expect(controller.items.map((item) => item.assetId), ['fresh']);
    expect(controller.roundId, roundBefore + 1);
    expect(controller.folderOptions.map((option) => option.name), ['Fresh']);
    expect(controller.loading, isFalse);

    gate.complete();
    await stale;
    expect(controller.items.map((item) => item.assetId), ['fresh']);
    expect(controller.roundId, roundBefore + 1);
    expect(controller.folderOptions.map((option) => option.name), ['Fresh']);
    expect(controller.folderOptions.single.includesSubfolders, isTrue);
    expect(controller.loading, isFalse);
    expect(controller.error, isNull);
    controller.dispose();
  });

  test('a stale load error cannot overwrite newer state', () async {
    final scripted = _ScriptedMediaRepository(db);
    final controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: scripted,
      watchRepository: watch,
      settings: settings,
      order: FeedOrder.weighted,
      muted: true,
      random: Random(12),
    );
    await controller.load();
    final gate = Completer<void>();
    scripted.script.addAll([
      () async {
        await gate.future;
        throw StateError('stale failure');
      },
      () async => [_item('fresh', album: 'Fresh/Camera')],
    ]);

    final stale = controller.load();
    final fresh = controller.load();
    await fresh;
    gate.complete();
    await stale;

    expect(controller.error, isNull);
    expect(controller.loading, isFalse);
    expect(controller.items.map((item) => item.assetId), ['fresh']);
    controller.dispose();
  });
}
