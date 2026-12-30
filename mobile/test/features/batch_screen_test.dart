import 'dart:io';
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
import 'package:local_reels/features/batch/batch_controller.dart';
import 'package:local_reels/features/batch/batch_screen.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

MediaItem _item(String id, {int durationMs = 10000}) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: '$id.mp4',
    albumPath: 'DCIM/Camera',
    mediaType: MediaType.video,
    durationMs: durationMs,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
    firstSeenAt: 1,
    lastSeenAt: 1,
  );
}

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

  Future<BatchController> loadController() async {
    final controller = BatchController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      batchRepository: batches,
      settings: settings,
      clock: clock,
    );
    await controller.load();
    return controller;
  }

  Future<void> pumpBatch(
    WidgetTester tester,
    BatchController controller, {
    PhotoManagerSource? photoSource,
  }) async {
    tester.view.physicalSize = const Size(420, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: BatchScreen(
          source: MediaSource.library(permissionScope: PermissionScope.full),
          mediaRepository: media,
          watchRepository: watch,
          batchRepository: batches,
          settings: settings,
          photoSource: photoSource ?? BatchScreenTestSource(),
          clock: clock,
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> settleAsync(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> disposeScreen(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
  }

  testWidgets('setup shows defaults and validates the size', (tester) async {
    final controller = await tester.runAsync(loadController);
    await pumpBatch(tester, controller!);

    expect(find.text('New batch for 2026-12-05'), findsOneWidget);
    expect(find.text('Whole library'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('batch-size-field')))
          .controller!
          .text,
      '10',
    );

    await tester.enterText(find.byKey(const Key('batch-size-field')), '0');
    await tester.tap(find.byKey(const Key('batch-start')));
    await tester.pump();
    expect(find.text('Enter a whole number from 1 to 500.'), findsOneWidget);

    await disposeScreen(tester);
  });

  testWidgets('setup shows the serverless no-media error', (tester) async {
    final controller = await tester.runAsync(loadController);
    await pumpBatch(tester, controller!);

    await tester.enterText(find.byKey(const Key('batch-size-field')), '5');
    await tester.tap(find.byKey(const Key('batch-start')));
    await settleAsync(tester);

    expect(find.text('No media is available in this scope.'), findsOneWidget);
    expect(find.text('Start batch'), findsOneWidget);

    await disposeScreen(tester);
  });

  testWidgets('previous choice can continue into the empty state', (
    tester,
  ) async {
    final controller = await tester.runAsync(() async {
      await batches.save(
        date: '2026-12-04',
        size: 1,
        folder: 'DCIM',
        assetIds: const ['missing'],
        createdAt: 1,
      );
      return loadController();
    });
    await pumpBatch(tester, controller!);

    expect(find.text("Today's batch"), findsOneWidget);
    expect(find.textContaining('Last time (2026-12-04)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('batch-continue')));
    await settleAsync(tester);

    expect(find.text("Today's batch is empty"), findsOneWidget);
    expect(find.byKey(const Key('batch-empty-add')), findsOneWidget);

    await disposeScreen(tester);
  });

  testWidgets('swiping past the last batch item starts a shuffled pass', (
    tester,
  ) async {
    final controller = await tester.runAsync(() async {
      await media.upsertAll([_photo('a'), _photo('b'), _photo('c')]);
      await batches.save(
        date: '2026-12-05',
        size: 3,
        folder: null,
        assetIds: const ['a', 'b', 'c'],
        createdAt: 1,
      );
      return loadController();
    });
    await pumpBatch(tester, controller!, photoSource: _BatchPhotoSource());

    final stored = [...controller.batch!.assetIds];
    expect(controller.phase, BatchPhase.feed);
    expect(controller.positionLabel, '1/3');

    final pageView = find.byType(PageView);
    Future<void> swipeToNext() async {
      await tester.drag(pageView, const Offset(0, -800));
      await tester.pumpAndSettle();
    }

    await swipeToNext();
    expect(controller.positionLabel, '2/3');
    await swipeToNext();
    expect(controller.positionLabel, '3/3');
    final last = controller.current!.assetId;

    await tester.drag(pageView, const Offset(0, -800));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(controller.positionLabel, '1/3');
    expect(controller.current!.assetId, isNot(last));
    expect(
      {for (final item in controller.items) item.assetId},
      {'a', 'b', 'c'},
    );
    expect(controller.batch!.assetIds, stored);

    await disposeScreen(tester);
  });

  testWidgets('batch rolls over when the local date changes on resume', (
    tester,
  ) async {
    final controller = await tester.runAsync(() async {
      await media.upsertAll([_photo('a')]);
      await batches.save(
        date: '2026-12-05',
        size: 1,
        folder: null,
        assetIds: const ['a'],
        createdAt: 1,
      );
      return loadController();
    });
    await pumpBatch(tester, controller!, photoSource: _BatchPhotoSource());
    expect(controller.phase, BatchPhase.feed);
    expect(find.text('1/1'), findsOneWidget);

    clock.advance(const Duration(days: 1).inMilliseconds);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await settleAsync(tester);

    expect(controller.today, '2026-12-06');
    expect(controller.phase, BatchPhase.choice);
    expect(find.text("Today's batch"), findsOneWidget);
    expect(find.textContaining('Last time (2026-12-05)'), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('batch caption formats long durations with hours', (
    tester,
  ) async {
    final controller = await tester.runAsync(() async {
      await media.upsertAll([
        _item(
          'long',
          durationMs: const Duration(
            hours: 1,
            minutes: 2,
            seconds: 3,
          ).inMilliseconds,
        ),
      ]);
      await batches.save(
        date: '2026-12-05',
        size: 1,
        folder: null,
        assetIds: const ['long'],
        createdAt: 1,
      );
      return loadController();
    });
    await pumpBatch(tester, controller!, photoSource: _BatchPhotoSource());

    expect(find.textContaining('1:02:03'), findsOneWidget);
    await disposeScreen(tester);
  });

  testWidgets('new set opens setup from the choice screen', (tester) async {
    final controller = await tester.runAsync(() async {
      await media.upsertAll([_item('a')]);
      await batches.save(
        date: '2026-12-04',
        size: 1,
        folder: null,
        assetIds: const ['a'],
        createdAt: 1,
      );
      return loadController();
    });
    await pumpBatch(tester, controller!);

    await tester.tap(find.byKey(const Key('batch-new-set')));
    await tester.pumpAndSettle();
    expect(find.text('New batch for 2026-12-05'), findsOneWidget);
    expect(find.byKey(const Key('batch-start')), findsOneWidget);

    await disposeScreen(tester);
  });
}

/// The setup/choice/empty tests never build [ReelPage]; this keeps the required
/// photo source dependency explicit without touching platform channels.
class BatchScreenTestSource extends PhotoManagerSource {}

class _BatchPhotoSource extends PhotoManagerSource {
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
