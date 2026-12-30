import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/app.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/data/settings/settings_store.dart';
import 'package:local_reels/data/watch/watch_event.dart';
import 'package:local_reels/data/watch/watch_repository.dart';
import 'package:local_reels/features/feed/feed_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

LibraryAsset _asset(String id) {
  return LibraryAsset(
    id: id,
    displayName: '$id.jpg',
    albumPath: 'DCIM/Camera',
    mediaType: MediaType.image,
    durationMs: 0,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
  );
}

class _FakePhotoSource extends PhotoManagerSource {
  PermissionScope permission = PermissionScope.full;
  List<LibraryAsset> assets = [_asset('a')];
  final List<Completer<void>> gates = [];
  int permissionQueries = 0;
  int permissionRequests = 0;
  int pageCalls = 0;
  int activePages = 0;
  int maxActivePages = 0;

  @override
  Future<PermissionScope> currentPermission() async {
    permissionQueries++;
    return permission;
  }

  @override
  Future<PermissionScope> requestPermission() async {
    permissionRequests++;
    return permission;
  }

  @override
  Future<List<MediaAlbum>> albums() async => const [];

  @override
  Future<void> openSystemSettings() async {}

  @override
  void invalidate() {}

  @override
  Future<int> count(MediaSource source) async => assets.length;

  @override
  Future<List<LibraryAsset>> page(
    MediaSource source, {
    required int page,
    required int size,
  }) async {
    pageCalls++;
    activePages++;
    if (activePages > maxActivePages) {
      maxActivePages = activePages;
    }
    try {
      final gate = gates.isEmpty ? null : gates.removeAt(0);
      if (gate != null) {
        await gate.future;
      }
      return page == 0 ? assets : const [];
    } finally {
      activePages--;
    }
  }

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

Future<void> _settle(WidgetTester tester, {int rounds = 8}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxRounds = 100,
}) async {
  for (var i = 0; i < maxRounds; i++) {
    if (condition()) {
      return;
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(condition(), isTrue, reason: 'condition not reached before timeout');
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late SettingsStore settings;
  late FakeClock clock;
  late _FakePhotoSource source;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    clock = FakeClock(DateTime(2026, 12, 5, 12).millisecondsSinceEpoch);
    settings = SettingsStore(db, clock: clock);
    source = _FakePhotoSource();
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> disposeApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await _settle(tester, rounds: 2);
  }

  testWidgets('resume re-checks permission and gates revoked access', (
    tester,
  ) async {
    await tester.runAsync(
      () => settings.saveSource(
        MediaSource.library(permissionScope: PermissionScope.full),
      ),
    );
    await tester.pumpWidget(
      LocalReelsApp(clock: clock, photoSource: source, database: db),
    );
    await _pumpUntil(
      tester,
      () => find.byType(FeedScreen).evaluate().isNotEmpty,
    );
    await _pumpUntil(tester, () => source.pageCalls >= 1);
    await _settle(tester);

    final media = MediaRepository(db);
    final watch = WatchRepository(db);
    await tester.runAsync(() async {
      await media.setFavorite('a', true);
      await watch.append(
        WatchEvent(
          assetId: 'a',
          startedAt: clock.nowMs(),
          endedAt: clock.nowMs() + 1000,
          watchedMs: 1000,
          recordedAt: clock.nowMs(),
        ),
      );
    });
    final queriesBefore = source.permissionQueries;

    source.permission = PermissionScope.denied;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _pumpUntil(
      tester,
      () => find.text('Media access needed').evaluate().isNotEmpty,
    );

    expect(source.permissionQueries, greaterThan(queriesBefore));
    expect(source.permissionRequests, 0);
    expect(find.byType(FeedScreen), findsNothing);
    final row = await tester.runAsync(() => media.byId('a'));
    expect(row, isNotNull);
    expect(row!.favorite, isTrue);
    expect(await tester.runAsync(watch.count), 1);
    await disposeApp(tester);
  });

  testWidgets('resume updates permission scope and requests a rescan', (
    tester,
  ) async {
    await tester.runAsync(
      () => settings.saveSource(
        MediaSource.library(permissionScope: PermissionScope.denied),
      ),
    );
    source.permission = PermissionScope.denied;
    await tester.pumpWidget(
      LocalReelsApp(clock: clock, photoSource: source, database: db),
    );
    await _pumpUntil(
      tester,
      () => find.text('Media access needed').evaluate().isNotEmpty,
    );
    expect(source.pageCalls, 0);

    source.permission = PermissionScope.full;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _pumpUntil(tester, () => source.pageCalls >= 1);
    await _pumpUntil(
      tester,
      () => find.byType(FeedScreen).evaluate().isNotEmpty,
    );
    await _settle(tester);

    expect(source.permissionRequests, 0);
    final saved = await tester.runAsync(settings.loadSource);
    expect(saved!.permissionScope, PermissionScope.full);
    final row = await tester.runAsync(() => MediaRepository(db).byId('a'));
    expect(row, isNotNull);
    await disposeApp(tester);
  });

  testWidgets('rescans serialize and coalesce requests to the latest', (
    tester,
  ) async {
    await tester.runAsync(
      () => settings.saveSource(
        MediaSource.library(permissionScope: PermissionScope.full),
      ),
    );
    final firstGate = Completer<void>();
    source.gates.add(firstGate);
    await tester.pumpWidget(
      LocalReelsApp(clock: clock, photoSource: source, database: db),
    );
    await _pumpUntil(tester, () => source.pageCalls == 1);
    expect(source.activePages, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester, rounds: 4);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester, rounds: 4);
    expect(source.pageCalls, 1);
    expect(source.maxActivePages, 1);

    firstGate.complete();
    await _pumpUntil(tester, () => source.pageCalls >= 2);
    await _settle(tester);

    expect(source.pageCalls, 2);
    expect(source.maxActivePages, 1);
    final row = await tester.runAsync(() => MediaRepository(db).byId('a'));
    expect(row, isNotNull);
    await disposeApp(tester);
  });
}
