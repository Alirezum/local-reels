import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/batch/batch_repository.dart';
import 'package:local_reels/data/db/app_database.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/media_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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

  test('schema 1 data survives the upgrade to schema 2', () async {
    final dir = await Directory.systemTemp.createTemp('local-reels-migration');
    addTearDown(() => dir.delete(recursive: true));
    final path = '${dir.path}/migration.db';

    final first = await AppDatabase.open(path: path, enableWal: false);
    await MediaRepository(first).upsertAll([_item('a')]);
    await first.close();

    final legacy = await databaseFactory.openDatabase(path);
    await legacy.execute('DROP TABLE daily_batches');
    await legacy.execute('PRAGMA user_version = 1');
    await legacy.close();

    final upgraded = await AppDatabase.open(path: path, enableWal: false);
    addTearDown(upgraded.close);
    expect((await MediaRepository(upgraded).eligible('all')).length, 1);

    final batches = BatchRepository(upgraded);
    final saved = await batches.save(
      date: '2026-12-05',
      size: 1,
      folder: null,
      assetIds: const ['a'],
      createdAt: 5,
    );
    expect(saved.assetIds, ['a']);
    expect((await batches.forDate('2026-12-05'))!.assetIds, ['a']);
  });
}
