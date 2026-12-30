import 'dart:async';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/core/clock.dart';
import 'package:local_reels/data/batch/batch_repository.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/features/batch/batch_controller.dart';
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

class _GatedMediaRepository extends MediaRepository {
  _GatedMediaRepository(super.db);

  Completer<void>? favoriteGate;
  Completer<void>? hiddenGate;
  Completer<void>? brokenGate;
  bool failFavorite = false;
  bool failHidden = false;
  bool failBroken = false;
  int favoriteCalls = 0;
  int hiddenCalls = 0;
  int brokenCalls = 0;

  @override
  Future<void> setFavorite(String assetId, bool favorite) async {
    favoriteCalls++;
    if (favoriteGate != null) {
      await favoriteGate!.future;
    }
    if (failFavorite) {
      throw StateError('favorite write failed');
    }
    await super.setFavorite(assetId, favorite);
  }

  @override
  Future<void> setHidden(String assetId, bool hidden) async {
    hiddenCalls++;
    if (hiddenGate != null) {
      await hiddenGate!.future;
    }
    if (failHidden) {
      throw StateError('hidden write failed');
    }
    await super.setHidden(assetId, hidden);
  }

  @override
  Future<void> markBroken(String assetId, String reason) async {
    brokenCalls++;
    if (brokenGate != null) {
      await brokenGate!.future;
    }
    if (failBroken) {
      throw StateError('broken write failed');
    }
    await super.markBroken(assetId, reason);
  }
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

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late MediaRepository media;
  late BatchRepository batches;
  late SettingsStore settings;
  late FakeClock clock;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
    batches = BatchRepository(db);
    clock = FakeClock(DateTime(2026, 12, 5, 12).millisecondsSinceEpoch);
    settings = SettingsStore(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  Future<BatchController> build({int seed = 5}) async {
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(seed),
    );
    await controller.load();
    return controller;
  }

  test(
    'starts in setup with 10/all defaults when there is no history',
    () async {
      final controller = await build();

      expect(controller.phase, BatchPhase.setup);
      expect(controller.defaultSize, 10);
      expect(controller.defaultFolder, isNull);
      expect(controller.today, '2026-12-05');
      expect(controller.items, isEmpty);
      controller.dispose();
    },
  );

  test('creates a batch from nested folders and persists defaults', () async {
    await media.upsertAll([
      _item('a', album: 'DCIM/Camera'),
      _item('b', album: 'DCIM/Screenshots'),
      _item('c', album: 'Pictures/Camera'),
      _item('d', album: 'DCIMX/Camera'),
    ]);
    final controller = await build();
    await controller.createNew(2, 'DCIM');

    expect(controller.phase, BatchPhase.feed);
    expect(controller.items, hasLength(2));
    expect(
      controller.items.map((item) => item.assetId).toSet().difference({
        'a',
        'b',
      }),
      isEmpty,
    );
    expect(controller.batch!.folder, 'DCIM');
    expect(controller.batch!.size, 2);
    expect(controller.batch!.assetIds, hasLength(2));
    expect(controller.batch!.assetIds.toSet(), {
      for (final item in controller.items) item.assetId,
    });
    expect(await settings.loadBatchSize(), 2);
    expect(await settings.loadBatchFolder(), 'DCIM');
    controller.dispose();
  });

  test('reopening today keeps the identical stored set', () async {
    await media.upsertAll([
      _item('a'),
      _item('b', album: 'DCIM/Other'),
      _item('c', album: 'Pictures'),
    ]);
    final first = await build(seed: 9);
    await first.createNew(2, null);
    final order = [for (final item in first.items) item.assetId];
    first.dispose();

    final second = await build(seed: 99);
    expect(second.phase, BatchPhase.feed);
    expect({for (final item in second.items) item.assetId}, order.toSet());
    expect(second.batch!.assetIds.toSet(), order.toSet());
    second.dispose();
  });

  test('offers a previous batch and copies it into today', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    await batches.save(
      date: '2026-12-04',
      size: 2,
      folder: 'DCIM',
      assetIds: const ['b', 'a'],
      createdAt: 1,
    );
    final controller = await build();

    expect(controller.phase, BatchPhase.choice);
    expect(controller.previous!.date, '2026-12-04');
    await controller.continueLast();

    expect(controller.phase, BatchPhase.feed);
    expect(controller.batch!.date, '2026-12-05');
    expect(controller.batch!.folder, 'DCIM');
    expect(controller.batch!.size, 2);
    expect(controller.batch!.assetIds, ['b', 'a']);
    expect({for (final item in controller.items) item.assetId}, {'b', 'a'});
    controller.dispose();
  });

  test('refuses to create a batch with no media in scope', () async {
    await media.upsertAll([_item('a', album: 'Pictures/Camera')]);
    final controller = await build();
    await controller.createNew(5, 'DCIM');

    expect(controller.phase, BatchPhase.setup);
    expect(controller.batch, isNull);
    expect(controller.actionError, contains('No media'));
    expect(await batches.forDate('2026-12-05'), isNull);
    controller.dispose();
  });

  test('stores fewer items when the scope is smaller than the size', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    await controller.createNew(30, null);

    expect(controller.batch!.size, 30);
    expect(controller.batch!.assetIds, ['a']);
    expect(controller.positionLabel, '1/1');
    controller.dispose();
  });

  test('adds one unused item without changing stored order', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();
    await controller.createNew(2, null);
    final before = [...controller.batch!.assetIds];

    await controller.addRandom();
    expect(controller.batch!.assetIds, hasLength(3));
    expect(controller.batch!.assetIds.take(2), before);
    expect(controller.batch!.assetIds.toSet(), {'a', 'b', 'c'});
    expect(controller.items, hasLength(3));

    await controller.addRandom();
    expect(controller.actionError, contains('No unused'));
    expect(controller.batch!.assetIds, hasLength(3));
    controller.dispose();
  });

  test('removes the active item from the stored batch', () async {
    await media.upsertAll([_item('a'), _item('b')]);
    final controller = await build();
    await controller.createNew(2, null);
    final removed = controller.current!.assetId;
    final remaining = controller.batch!.assetIds.firstWhere(
      (id) => id != removed,
    );

    await controller.removeActive();
    expect(controller.batch!.assetIds, [remaining]);
    expect(controller.items.single.assetId, remaining);
    expect(controller.phase, BatchPhase.feed);

    await controller.removeActive();
    expect(controller.phase, BatchPhase.empty);
    expect(controller.batch!.assetIds, isEmpty);
    expect(controller.positionLabel, '0/0');
    controller.dispose();
  });

  test(
    'hiding and broken skips keep the stored batch but remove the item',
    () async {
      await media.upsertAll([_item('a'), _item('b'), _item('c')]);
      final controller = await build();
      await controller.createNew(3, null);
      final first = controller.current!.assetId;

      await controller.hideActive();
      expect(controller.items.any((item) => item.assetId == first), isFalse);
      expect(controller.batch!.assetIds, hasLength(3));
      expect((await media.byId(first))!.hidden, isTrue);

      final second = controller.current!.assetId;
      await controller.markBrokenAndSkip();
      expect(controller.items.any((item) => item.assetId == second), isFalse);
      expect(controller.batch!.assetIds, hasLength(3));
      expect((await media.byId(second))!.broken, isTrue);
      controller.dispose();
    },
  );

  test('keyed broken skip removes only the referenced batch item', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c')]);
    final controller = await build();
    await controller.createNew(3, null);
    final currentId = controller.current!.assetId;
    final targetId = controller.items
        .map((item) => item.assetId)
        .firstWhere((id) => id != currentId);

    await controller.markBrokenAndSkip(targetId);

    expect(controller.items.any((item) => item.assetId == targetId), isFalse);
    expect(controller.current!.assetId, currentId);
    expect((await media.byId(targetId))!.broken, isTrue);
    expect((await media.byId(currentId))!.broken, isFalse);
    controller.dispose();
  });

  test('favorites persist without changing the batch', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    await controller.createNew(1, null);

    await controller.toggleFavorite();
    expect(controller.current!.favorite, isTrue);
    expect((await media.byId('a'))!.favorite, isTrue);
    expect(controller.batch!.assetIds, ['a']);
    controller.dispose();
  });

  test('mute follows the shared playback setting', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    expect(controller.muted, isTrue);

    await controller.toggleMute();
    expect(controller.muted, isFalse);
    expect(await settings.loadMuted(), isFalse);
    controller.dispose();
  });

  test('advances through a pass and reshuffles at the end', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c'), _item('d')]);
    final controller = await build(seed: 5);
    await controller.createNew(4, null);
    final stored = [...controller.batch!.assetIds];
    final firstPass = [for (final item in controller.items) item.assetId];
    expect(controller.positionLabel, '1/4');

    for (var i = 0; i < controller.items.length - 1; i++) {
      controller.advance();
    }
    expect(controller.positionLabel, '4/4');
    final last = controller.current!.assetId;

    controller.advance();
    final secondPass = [for (final item in controller.items) item.assetId];
    expect(controller.positionLabel, '1/4');
    expect(controller.index, 0);
    expect(secondPass.toSet(), firstPass.toSet());
    expect(secondPass, hasLength(4));
    expect(secondPass.first, isNot(last));
    expect(controller.batch!.assetIds, stored);
    controller.dispose();
  });

  test('every pass is a permutation of the stored set', () async {
    await media.upsertAll([_item('a'), _item('b'), _item('c'), _item('d')]);
    final controller = await build(seed: 12);
    await controller.createNew(4, null);
    final stored = {...controller.batch!.assetIds};

    for (var pass = 0; pass < 40; pass++) {
      expect({for (final item in controller.items) item.assetId}, stored);
      expect(controller.items, hasLength(4));
      for (var i = 0; i < controller.items.length - 1; i++) {
        controller.advance();
      }
      final last = controller.current!.assetId;
      controller.advance();
      expect(controller.current!.assetId, isNot(last));
    }
    controller.dispose();
  });

  test('a single-item batch loops and keeps its pass', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    await controller.createNew(1, null);

    expect(controller.items.single.assetId, 'a');
    expect(controller.positionLabel, '1/1');
    controller.advance();
    expect(controller.items.single.assetId, 'a');
    expect(controller.positionLabel, '1/1');
    controller.advance();
    expect(controller.items.single.assetId, 'a');
    expect(controller.batch!.assetIds, ['a']);
    controller.dispose();
  });

  test('setup can be cancelled back to the feed or previous choice', () async {
    await media.upsertAll([_item('a'), _item('b')]);
    await batches.save(
      date: '2026-12-04',
      size: 1,
      folder: null,
      assetIds: const ['a'],
      createdAt: 1,
    );
    final controller = await build();
    expect(controller.phase, BatchPhase.choice);
    controller.openSetup();
    expect(controller.canCancelSetup, isTrue);
    controller.cancelSetup();
    expect(controller.phase, BatchPhase.choice);

    await controller.continueLast();
    controller.openSetup();
    controller.cancelSetup();
    expect(controller.phase, BatchPhase.feed);
    expect(controller.items, hasLength(1));
    controller.dispose();
  });

  test('root folder scope only selects empty album paths', () async {
    await media.upsertAll([_item('a', album: ''), _item('b', album: 'DCIM')]);
    final controller = await build();
    await controller.createNew(5, '(root)');

    expect(controller.batch!.assetIds, ['a']);
    expect(controller.scopeLabel, 'Root folder');
    controller.dispose();
  });

  test('validates the size range', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    await controller.createNew(0, null);
    expect(controller.actionError, contains('between 1 and 500'));
    expect(controller.phase, BatchPhase.setup);
    expect(controller.batch, isNull);
    controller.dispose();
  });

  test('date key changes with the clock on a fresh load', () async {
    await media.upsertAll([_item('a')]);
    final first = await build();
    await first.createNew(1, null);
    first.dispose();

    clock.advance(const Duration(days: 1).inMilliseconds);
    final nextDay = await build();
    expect(nextDay.today, '2026-12-06');
    expect(nextDay.phase, BatchPhase.choice);
    expect(nextDay.previous!.date, '2026-12-05');
    nextDay.dispose();
  });

  test('favorite action is busy-guarded and rolls back on error', () async {
    final repo = _GatedMediaRepository(db);
    await repo.upsertAll([_item('a')]);
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: repo,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(5),
    );
    await controller.load();
    await controller.createNew(1, null);
    expect(controller.current!.favorite, isFalse);

    final gate = Completer<void>();
    repo
      ..favoriteGate = gate
      ..failFavorite = true;
    final first = controller.toggleFavorite();
    expect(controller.busy, isTrue);
    expect(controller.current!.favorite, isTrue);

    await controller.toggleFavorite();
    expect(repo.favoriteCalls, 1);

    gate.complete();
    await first;
    expect(controller.busy, isFalse);
    expect(controller.current!.favorite, isFalse);
    expect(controller.actionError, contains('favorite write failed'));
    expect((await repo.byId('a'))!.favorite, isFalse);
    controller.dispose();
  });

  test('hide failure keeps the visible item and surfaces the error', () async {
    final repo = _GatedMediaRepository(db);
    await repo.upsertAll([_item('a')]);
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: repo,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(5),
    );
    await controller.load();
    await controller.createNew(1, null);

    final gate = Completer<void>();
    repo
      ..hiddenGate = gate
      ..failHidden = true;
    final first = controller.hideActive();
    expect(controller.busy, isTrue);
    await controller.hideActive();
    expect(repo.hiddenCalls, 1);

    gate.complete();
    await first;
    expect(controller.busy, isFalse);
    expect(controller.items.single.assetId, 'a');
    expect(controller.phase, BatchPhase.feed);
    expect(controller.actionError, contains('hidden write failed'));
    expect((await repo.byId('a'))!.hidden, isFalse);
    controller.dispose();
  });

  test('keyed broken failure keeps the item and surfaces the error', () async {
    final repo = _GatedMediaRepository(db);
    await repo.upsertAll([_item('a')]);
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: repo,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(5),
    );
    await controller.load();
    await controller.createNew(1, null);

    final gate = Completer<void>();
    repo
      ..brokenGate = gate
      ..failBroken = true;
    final first = controller.markBrokenAndSkip('a');
    expect(controller.busy, isTrue);
    await controller.markBrokenAndSkip('a');
    expect(repo.brokenCalls, 1);

    gate.complete();
    await first;
    expect(controller.busy, isFalse);
    expect(controller.items.single.assetId, 'a');
    expect(controller.actionError, contains('broken write failed'));
    expect((await repo.byId('a'))!.broken, isFalse);
    controller.dispose();
  });

  test('checkDayRollover reloads when the local date changes', () async {
    await media.upsertAll([_item('a')]);
    final controller = await build();
    await controller.createNew(1, null);
    expect(controller.today, '2026-12-05');
    expect(controller.phase, BatchPhase.feed);

    await controller.checkDayRollover();
    expect(controller.today, '2026-12-05');
    expect(controller.phase, BatchPhase.feed);

    clock.advance(const Duration(days: 1).inMilliseconds);
    await controller.checkDayRollover();
    expect(controller.today, '2026-12-06');
    expect(controller.phase, BatchPhase.choice);
    expect(controller.previous!.date, '2026-12-05');
    controller.dispose();
  });

  test('stale loads cannot publish folder metadata or errors', () async {
    final repo = _ScriptedMediaRepository(db);
    await repo.upsertAll([_item('a')]);
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: repo,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(5),
    );
    await controller.load();
    final gate = Completer<void>();
    repo.script.addAll([
      () async {
        await gate.future;
        return [_item('old', album: 'Old/Camera')];
      },
      () async => [_item('fresh', album: 'Fresh/Camera')],
    ]);

    final stale = controller.load();
    final fresh = controller.load();
    await fresh;
    expect(controller.folderOptions.map((option) => option.name), ['Fresh']);

    gate.complete();
    await stale;
    expect(controller.folderOptions.map((option) => option.name), ['Fresh']);
    expect(controller.error, isNull);
    controller.dispose();
  });

  test('stale load errors cannot overwrite newer state', () async {
    final repo = _ScriptedMediaRepository(db);
    await repo.upsertAll([_item('a')]);
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: repo,
      batchRepository: batches,
      settings: settings,
      clock: clock,
      random: Random(5),
    );
    await controller.load();
    final gate = Completer<void>();
    repo.script.addAll([
      () async {
        await gate.future;
        throw StateError('stale batch failure');
      },
      () async => [_item('fresh', album: 'Fresh/Camera')],
    ]);

    final stale = controller.load();
    final fresh = controller.load();
    await fresh;
    gate.complete();
    await stale;

    expect(controller.error, isNull);
    expect(controller.phase, BatchPhase.setup);
    expect(controller.folderOptions.map((option) => option.name), ['Fresh']);
    controller.dispose();
  });

  test('uses an injectable clock type', () {
    expect(clock, isA<Clock>());
  });
}
