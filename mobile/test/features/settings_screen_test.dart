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
import 'package:local_reels/features/settings/settings_screen.dart';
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
    clock = FakeClock(DateTime(2026, 12, 6, 12).millisecondsSinceEpoch);
    settings = SettingsStore(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('settings still exposes filters, batch, dashboard, and hidden', (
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

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: SettingsScreen(
          controller: controller,
          mediaRepository: media,
          watchRepository: watch,
          batchRepository: batches,
          photoSource: _TestPhotoSource(),
          clock: clock,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Feed filters'), findsOneWidget);
    expect(find.text('Daily batch'), findsOneWidget);
    expect(find.text('Watch dashboard'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Hidden items'), 200);
    expect(find.text('Hidden items'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
