import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/core/clock.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/dashboard/dashboard_controller.dart';
import 'package:local_reels/features/dashboard/dashboard_screen.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FixedClock extends Clock {
  _FixedClock(this.value);

  final DateTime value;

  @override
  DateTime now() => value;

  @override
  int nowMs() => value.millisecondsSinceEpoch;
}

MediaItem _item(String id) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: '$id.mp4',
    albumPath: 'DCIM/Camera',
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

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
    watch = WatchRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<DashboardController> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(420, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = DashboardController(
      mediaRepository: media,
      watchRepository: watch,
      clock: _FixedClock(DateTime(2026, 12, 3, 12)),
    );
    addTearDown(controller.dispose);
    await tester.runAsync(controller.load);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: DashboardScreen(
          mediaRepository: media,
          watchRepository: watch,
          clock: _FixedClock(DateTime(2026, 12, 3, 12)),
          controller: controller,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('shows an informative empty state without history', (
    tester,
  ) async {
    await pumpDashboard(tester);

    expect(find.text('No watch history yet'), findsOneWidget);
    expect(find.text('0s'), findsWidgets);
    expect(find.text('Activity'), findsNothing);
  });

  testWidgets('renders summary, activity, top item, and folder', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await media.upsertAll([_item('a')]);
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 0,
          endedAt: 60000,
          watchedMs: 60000,
          recordedAt: DateTime(2026, 12, 3, 10).millisecondsSinceEpoch,
        ),
      );
    });
    await pumpDashboard(tester);

    expect(find.text('1m 0s'), findsWidgets);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('No watch history yet'), findsNothing);

    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('a.mp4'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('Most watched'), findsOneWidget);
    expect(find.text('a.mp4'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('DCIM'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('DCIM'), findsOneWidget);
  });

  testWidgets('range and grouping controls update the dashboard', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await media.upsertAll([_item('a')]);
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: 0,
          endedAt: 5000,
          watchedMs: 5000,
          recordedAt: DateTime(2026, 12, 3, 10).millisecondsSinceEpoch,
        ),
      );
    });
    await pumpDashboard(tester);

    expect(find.textContaining('Last 30 days'), findsWidgets);
    await tester.tap(find.text('7 days'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Last 7 days'), findsWidgets);

    await tester.tap(find.text('Weekly'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly'), findsOneWidget);
  });
}
