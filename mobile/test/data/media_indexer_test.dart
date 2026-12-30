import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_indexer.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:local_reels/data/media/media_source.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../support/fake_clock.dart';

LibraryAsset _asset(
  String id, {
  int modifiedAt = 1,
  MediaType type = MediaType.video,
}) {
  return LibraryAsset(
    id: id,
    displayName: '$id.mp4',
    albumPath: 'Camera',
    mediaType: type,
    durationMs: type == MediaType.video ? 12000 : 0,
    width: 1080,
    height: 1920,
    modifiedAt: modifiedAt,
  );
}

class _FakePhotoSource extends PhotoManagerSource {
  _FakePhotoSource(this.assets);

  List<LibraryAsset> assets;

  @override
  Future<int> count(MediaSource source) async => assets.length;

  @override
  Future<List<LibraryAsset>> page(
    MediaSource source, {
    required int page,
    required int size,
  }) async {
    final start = page * size;
    if (start >= assets.length) {
      return const [];
    }
    final end = start + size > assets.length ? assets.length : start + size;
    return assets.sublist(start, end);
  }
}

class _InterruptingPhotoSource extends _FakePhotoSource {
  _InterruptingPhotoSource(super.assets, {required this.failOnPage});

  final int failOnPage;

  @override
  Future<List<LibraryAsset>> page(
    MediaSource source, {
    required int page,
    required int size,
  }) async {
    if (page == failOnPage) {
      throw StateError('scan interrupted');
    }
    return super.page(source, page: page, size: size);
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late MediaRepository repository;
  late FakeClock clock;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    repository = MediaRepository(db);
    clock = FakeClock(1000);
  });

  tearDown(() async {
    await db.close();
  });

  MediaSource source() =>
      MediaSource.library(permissionScope: PermissionScope.full);

  test(
    'indexes pages, reports progress, and signals the first batch',
    () async {
      final photoSource = _FakePhotoSource([
        _asset('a'),
        _asset('b'),
        _asset('c'),
        _asset('d'),
        _asset('e'),
      ]);
      final indexer = MediaIndexer(
        source: photoSource,
        repository: repository,
        clock: clock,
        pageSize: 2,
      );

      final progress = <String>[];
      var firstBatch = 0;
      final updated = await indexer.index(
        source(),
        onProgress: (done, total) => progress.add('$done/$total'),
        onFirstBatch: () => firstBatch++,
      );

      expect(progress, ['2/5', '4/5', '5/5']);
      expect(firstBatch, 1);
      expect(await repository.countEligible('all'), 5);
      expect(updated.lastIndexedAt, 1000);
    },
  );

  test('second scan marks removed media unavailable and keeps flags', () async {
    final photoSource = _FakePhotoSource([
      _asset('a'),
      _asset('b'),
      _asset('c'),
    ]);
    final indexer = MediaIndexer(
      source: photoSource,
      repository: repository,
      clock: clock,
      pageSize: 2,
    );
    await indexer.index(source());
    await repository.setFavorite('a', true);

    clock.advance(1000);
    photoSource.assets = [_asset('b'), _asset('c')];
    await indexer.index(source());

    final removed = await repository.byId('a');
    expect(removed!.available, isFalse);
    expect(removed.favorite, isTrue);
    expect(await repository.eligible('all'), hasLength(2));
  });

  test('reappearing media becomes available again', () async {
    final photoSource = _FakePhotoSource([_asset('a'), _asset('b')]);
    final indexer = MediaIndexer(
      source: photoSource,
      repository: repository,
      clock: clock,
      pageSize: 2,
    );
    await indexer.index(source());
    clock.advance(1000);
    photoSource.assets = [_asset('b')];
    await indexer.index(source());
    expect((await repository.byId('a'))!.available, isFalse);

    clock.advance(1000);
    photoSource.assets = [_asset('a', modifiedAt: 2), _asset('b')];
    await indexer.index(source());
    final restored = await repository.byId('a');
    expect(restored!.available, isTrue);
    expect(restored.broken, isFalse);
  });

  test(
    'a complete rescan clears broken flags for the scanned source',
    () async {
      final photoSource = _FakePhotoSource([_asset('a'), _asset('b')]);
      final indexer = MediaIndexer(
        source: photoSource,
        repository: repository,
        clock: clock,
        pageSize: 10,
      );
      await indexer.index(source());
      await repository.markBroken('a', 'decode failed');
      expect(await repository.eligible('all'), hasLength(1));

      clock.advance(1000);
      await indexer.index(source());

      expect((await repository.byId('a'))!.broken, isFalse);
      expect(await repository.eligible('all'), hasLength(2));
    },
  );

  test('an interrupted rescan leaves broken flags untouched', () async {
    final photoSource = _InterruptingPhotoSource([
      _asset('a'),
      _asset('b'),
      _asset('c'),
    ], failOnPage: 1);
    final indexer = MediaIndexer(
      source: photoSource,
      repository: repository,
      clock: clock,
      pageSize: 1,
    );
    await repository.upsertAll([
      LibraryAsset(
        id: 'b',
        displayName: 'b.mp4',
        albumPath: 'Camera',
        mediaType: MediaType.video,
        durationMs: 12000,
        width: 1080,
        height: 1920,
        modifiedAt: 1,
      ).toMediaItem(sourceId: 'all', sourceName: 'All', seenAt: 1),
    ]);
    await repository.markBroken('b', 'decode failed');

    await expectLater(indexer.index(source()), throwsStateError);

    expect((await repository.byId('b'))!.broken, isTrue);
  });

  test('an empty source completes and marks everything unavailable', () async {
    final photoSource = _FakePhotoSource([_asset('a')]);
    final indexer = MediaIndexer(
      source: photoSource,
      repository: repository,
      clock: clock,
      pageSize: 10,
    );
    await indexer.index(source());
    clock.advance(1000);
    photoSource.assets = [];
    await indexer.index(source());
    expect(await repository.countEligible('all'), 0);
  });
}
