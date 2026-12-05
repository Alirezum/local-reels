import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/batch/batch_repository.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  late AppDatabase db;
  late BatchRepository batches;

  setUp(() async {
    db = await AppDatabase.open(path: inMemoryDatabasePath, enableWal: false);
    batches = BatchRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('saves and reads an ordered batch by date', () async {
    final saved = await batches.save(
      date: '2026-12-05',
      size: 3,
      folder: 'DCIM',
      assetIds: const ['c', 'a', 'b'],
      createdAt: 1000,
    );
    expect(saved.assetIds, ['c', 'a', 'b']);
    expect(saved.createdAt, 1000);

    final loaded = await batches.forDate('2026-12-05');
    expect(loaded, isNotNull);
    expect(loaded!.size, 3);
    expect(loaded.folder, 'DCIM');
    expect(loaded.assetIds, ['c', 'a', 'b']);
    expect(await batches.forDate('2026-12-06'), isNull);
  });

  test('updates a batch without changing its original created time', () async {
    await batches.save(
      date: '2026-12-05',
      size: 3,
      folder: null,
      assetIds: const ['a', 'b', 'c'],
      createdAt: 1000,
    );
    final updated = await batches.save(
      date: '2026-12-05',
      size: 2,
      folder: 'Pictures',
      assetIds: const ['a', 'c'],
      createdAt: 9000,
    );

    expect(updated.createdAt, 1000);
    expect(updated.size, 2);
    expect(updated.folder, 'Pictures');
    expect(updated.assetIds, ['a', 'c']);
  });

  test('returns the newest earlier batch only', () async {
    await batches.save(
      date: '2026-12-01',
      size: 2,
      folder: null,
      assetIds: const ['old'],
      createdAt: 1,
    );
    await batches.save(
      date: '2026-12-04',
      size: 2,
      folder: null,
      assetIds: const ['new'],
      createdAt: 2,
    );
    await batches.save(
      date: '2026-12-05',
      size: 2,
      folder: null,
      assetIds: const ['today'],
      createdAt: 3,
    );

    final previous = await batches.previousBefore('2026-12-05');
    expect(previous!.date, '2026-12-04');
    expect(previous.assetIds, ['new']);
    expect(await batches.previousBefore('2026-12-01'), isNull);
  });

  test('normalizes the folder and deduplicates IDs', () async {
    final saved = await batches.save(
      date: '2026-12-05',
      size: 3,
      folder: '  DCIM/Camera/  ',
      assetIds: const ['a', '', 'a', 'b', 'b'],
      createdAt: 1,
    );
    expect(saved.folder, 'DCIM/Camera');
    expect(saved.assetIds, ['a', 'b']);
  });

  test(
    'treats malformed or duplicate stored IDs as an empty/deduped list',
    () async {
      await db.db.insert('daily_batches', {
        'date': '2026-12-05',
        'size': 3,
        'folder': null,
        'asset_ids': 'not-json',
        'created_at': 1,
      });
      expect((await batches.forDate('2026-12-05'))!.assetIds, isEmpty);

      await db.db.update(
        'daily_batches',
        {'asset_ids': '["a", 5, "", "a", "b"]'},
        where: 'date = ?',
        whereArgs: ['2026-12-05'],
      );
      expect((await batches.forDate('2026-12-05'))!.assetIds, ['a', 'b']);
    },
  );

  test('rejects sizes outside 1-500', () async {
    expect(
      () => batches.save(
        date: '2026-12-05',
        size: 0,
        folder: null,
        assetIds: const ['a'],
        createdAt: 1,
      ),
      throwsArgumentError,
    );
    expect(
      () => batches.save(
        date: '2026-12-05',
        size: 501,
        folder: null,
        assetIds: const ['a'],
        createdAt: 1,
      ),
      throwsArgumentError,
    );
  });
}
