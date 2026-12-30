import 'dart:async';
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
  _TestPhotoSource({this.throwThumbnail = false});

  final bool throwThumbnail;
  int thumbnailCalls = 0;

  @override
  Future<File?> fileFor(String assetId) async => null;

  @override
  Future<Uint8List?> thumbnailFor(
    String assetId, {
    required int width,
    required int height,
  }) async {
    thumbnailCalls++;
    if (throwThumbnail) {
      throw StateError('thumbnail failed');
    }
    return null;
  }
}

class _GatedMediaRepository extends MediaRepository {
  _GatedMediaRepository(super.db);

  Completer<void>? hiddenGate;
  bool failHidden = false;
  int hiddenCalls = 0;

  @override
  Future<void> setHidden(String assetId, bool hidden) async {
    hiddenCalls++;
    if (hiddenGate != null) {
      await hiddenGate!.future;
    }
    if (failHidden) {
      throw StateError('storage write failed');
    }
    await super.setHidden(assetId, hidden);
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

  testWidgets(
    'hidden thumbnails request once per item/source across rebuilds',
    (tester) async {
      await tester.runAsync(() => media.upsertAll([_item('a', hidden: true)]));
      final source = _TestPhotoSource();
      late StateSetter rebuild;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return HiddenScreen(
                mediaRepository: media,
                photoSource: source,
                muted: true,
              );
            },
          ),
        ),
      );
      await settle(tester);
      expect(source.thumbnailCalls, 1);

      rebuild(() {});
      await tester.pumpAndSettle();
      rebuild(() {});
      await tester.pumpAndSettle();

      expect(source.thumbnailCalls, 1);
    },
  );

  testWidgets('thumbnail errors fall back to the placeholder', (tester) async {
    await tester.runAsync(() => media.upsertAll([_item('a', hidden: true)]));
    final source = _TestPhotoSource(throwThumbnail: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: HiddenScreen(
          mediaRepository: media,
          photoSource: source,
          muted: true,
        ),
      ),
    );
    await settle(tester);

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.image_outlined), findsOneWidget);
  });

  testWidgets('restore failure keeps the row and disables duplicate taps', (
    tester,
  ) async {
    final repo = _GatedMediaRepository(db);
    await tester.runAsync(() => repo.upsertAll([_item('a', hidden: true)]));
    final gate = Completer<void>();
    repo
      ..hiddenGate = gate
      ..failHidden = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: HiddenScreen(
          mediaRepository: repo,
          photoSource: _TestPhotoSource(),
          muted: true,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('a.jpg'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pump();
    expect(repo.hiddenCalls, 1);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Restore'))
          .onPressed,
      isNull,
    );

    gate.complete();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.textContaining('Could not restore'), findsOneWidget);
    expect((await tester.runAsync(() => repo.byId('a')))!.hidden, isTrue);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Restore'))
          .onPressed,
      isNotNull,
    );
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
