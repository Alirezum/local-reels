import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/features/settings/hidden_screen.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

MediaItem _item(String id, {bool hidden = false}) {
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
    hidden: hidden,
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

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    media = MediaRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> pumpHidden(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: HiddenScreen(
          mediaRepository: media,
          photoSource: _TestPhotoSource(),
          muted: true,
        ),
      ),
    );
    await settle(tester);
  }

  testWidgets('tapping a hidden row opens the preview and back returns', (
    tester,
  ) async {
    await tester.runAsync(() => media.upsertAll([_item('a', hidden: true)]));
    await pumpHidden(tester);

    expect(find.text('a.jpg'), findsOneWidget);
    await tester.tap(find.text('a.jpg'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hidden-preview')), findsOneWidget);
    expect(find.text('a.jpg'), findsWidgets);

    await tester.tap(find.byKey(const Key('hidden-preview-back')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('hidden-preview')), findsNothing);
    expect(find.text('a.jpg'), findsOneWidget);
  });

  testWidgets('restore still removes the item from the hidden list', (
    tester,
  ) async {
    await tester.runAsync(() => media.upsertAll([_item('a', hidden: true)]));
    await pumpHidden(tester);

    await tester.tap(find.text('Restore'));
    await settle(tester);

    final restored = await tester.runAsync(() => media.byId('a'));
    expect(restored!.hidden, isFalse);
    expect(find.text('No hidden items'), findsOneWidget);
  });
}
