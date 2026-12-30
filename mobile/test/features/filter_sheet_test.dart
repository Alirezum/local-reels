import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/feed_filter.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/feed/feed_controller.dart';
import 'package:local_reels/features/feed/widgets/filter_sheet.dart';
import 'package:local_reels/services/discovery/selection.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

MediaItem _item(String id, String album) {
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
  late FeedController controller;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    final media = MediaRepository(db);
    final watch = WatchRepository(db);
    final settings = SettingsStore(db);
    await media.upsertAll([
      _item('a', 'DCIM/Camera'),
      _item('b', 'DCIM/Screenshots'),
      _item('c', 'Pictures/Screenshots'),
      _item('d', 'Flat'),
      _item('e', ''),
    ]);
    controller = FeedController(
      source: MediaSource.library(permissionScope: PermissionScope.full),
      mediaRepository: media,
      watchRepository: watch,
      settings: settings,
      order: FeedOrder.weighted,
      muted: true,
      filter: FeedFilter.none,
      random: Random(3),
    );
    await controller.load();
  });

  tearDown(() async {
    controller.dispose();
    await db.close();
  });

  Future<void> pumpSheet(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: FilterSheet(controller: controller)),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('lists folders with recursive counts and toggles them', (
    tester,
  ) async {
    await pumpSheet(tester);

    expect(find.text('2 items  ·  includes subfolders'), findsOneWidget);
    expect(find.text('1 item  ·  includes subfolders'), findsOneWidget);
    expect(find.text('1 item'), findsNWidgets(2));
    expect(find.text('Root folder'), findsOneWidget);

    await tester.tap(find.text('DCIM'));
    await tester.pump();
    expect(controller.filter.folders, {'DCIM'});
    final checkbox = tester.widget<CheckboxListTile>(
      find.widgetWithText(CheckboxListTile, 'DCIM'),
    );
    expect(checkbox.value, isTrue);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
  });

  testWidgets('favorites switch is wired', (tester) async {
    await pumpSheet(tester);

    await tester.tap(find.text('Favorites only'));
    await tester.pump();
    expect(controller.filter.favoritesOnly, isTrue);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
  });
}
