import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/batch/batch_repository.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/feed/feed_controller.dart';
import 'package:local_reels/features/feed/feed_screen.dart';
import 'package:local_reels/services/discovery/selection.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _photo(String id) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: '$id.jpg',
    albumPath: 'DCIM/Camera',
    mediaType: MediaType.image,
    durationMs: 0,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
    firstSeenAt: 1,
    lastSeenAt: 1,
  );
}

class _TestPhotoSource extends PhotoManagerSource {
  @override
  Future<File?> fileFor(String assetId) async => null;

  @override
  Future<Uint8List?> thumbnailFor(
    String assetId, {
    required int width,
    required int height,
  }) async {
    return null;
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late MediaRepository media;
  late WatchRepository watch;
  late BatchRepository batches;
  late SettingsStore settings;
  late FakeClock clock;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
    watch = WatchRepository(db);
    batches = BatchRepository(db);
    clock = FakeClock(DateTime(2026, 12, 5, 12).millisecondsSinceEpoch);
    settings = SettingsStore(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('swiping past the last slide starts a new round', (tester) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync<FeedController>(() async {
      await media.upsertAll([_photo('a'), _photo('b'), _photo('c')]);
      final created = FeedController(
        source: MediaSource.library(permissionScope: PermissionScope.full),
        mediaRepository: media,
        watchRepository: watch,
        settings: settings,
        order: FeedOrder.weighted,
        muted: true,
        random: Random(3),
      );
      await created.load();
      return created;
    }))!;
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: FeedScreen(
          controller: controller,
          mediaRepository: media,
          watchRepository: watch,
          batchRepository: batches,
          photoSource: _TestPhotoSource(),
          onChangeSource: () {},
          onRescan: null,
          indexing: false,
          clock: clock,
        ),
      ),
    );
    await tester.pump();

    final pageView = find.byType(PageView);
    expect(pageView, findsOneWidget);
    expect(controller.index, 0);

    Future<void> swipeUp() async {
      await tester.drag(pageView, const Offset(0, -800));
      await tester.pumpAndSettle();
    }

    await swipeUp();
    expect(controller.index, 1);
    await swipeUp();
    expect(controller.index, 2);
    final lastShown = controller.current!.assetId;
    final roundBefore = controller.roundId;

    await tester.drag(pageView, const Offset(0, -800));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('feed-round-gate')), findsOneWidget);

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(controller.roundId, greaterThan(roundBefore));
    expect(controller.index, 0);
    expect(controller.current!.assetId, isNot(lastShown));
    expect(find.byKey(const Key('feed-round-gate')), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('feed chrome leaves filters, batch, and dashboard to settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = (await tester.runAsync<FeedController>(() async {
      await media.upsertAll([_photo('a'), _photo('b')]);
      final created = FeedController(
        source: MediaSource.library(permissionScope: PermissionScope.full),
        mediaRepository: media,
        watchRepository: watch,
        settings: settings,
        order: FeedOrder.weighted,
        muted: true,
        random: Random(4),
      );
      await created.load();
      return created;
    }))!;
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: FeedScreen(
          controller: controller,
          mediaRepository: media,
          watchRepository: watch,
          batchRepository: batches,
          photoSource: _TestPhotoSource(),
          onChangeSource: () {},
          onRescan: null,
          clock: clock,
        ),
      ),
    );
    await tester.pump();
    final semantics = tester.ensureSemantics();

    expect(find.bySemanticsLabel('Filters'), findsNothing);
    expect(find.bySemanticsLabel('Filters active: 1'), findsNothing);
    expect(find.bySemanticsLabel('Daily batch'), findsNothing);
    expect(find.bySemanticsLabel('Watch dashboard'), findsNothing);
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(find.bySemanticsLabel('Unmute videos'), findsOneWidget);
    expect(find.bySemanticsLabel('Add to favorites'), findsOneWidget);
    expect(find.bySemanticsLabel('Hide this item'), findsOneWidget);

    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('resuming only restores foreground playback state', (
    tester,
  ) async {
    final controller = (await tester.runAsync<FeedController>(() async {
      await media.upsertAll([_photo('a'), _photo('b')]);
      final created = FeedController(
        source: MediaSource.library(permissionScope: PermissionScope.full),
        mediaRepository: media,
        watchRepository: watch,
        settings: settings,
        order: FeedOrder.weighted,
        muted: true,
        random: Random(5),
      );
      await created.load();
      return created;
    }))!;
    addTearDown(controller.dispose);
    var rescans = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: FeedScreen(
          controller: controller,
          mediaRepository: media,
          watchRepository: watch,
          batchRepository: batches,
          photoSource: _TestPhotoSource(),
          onChangeSource: () {},
          onRescan: () async => rescans++,
          clock: clock,
        ),
      ),
    );
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(rescans, 0);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
