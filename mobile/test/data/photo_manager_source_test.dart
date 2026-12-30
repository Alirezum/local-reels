import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/data/media/thumbnail_cache.dart';
import 'package:photo_manager/photo_manager.dart';

AssetEntity _asset(String id) {
  return AssetEntity(id: id, typeInt: 2, width: 1080, height: 1920);
}

void main() {
  test('availability timeout fails closed for file and thumbnail', () async {
    final pending = Completer<bool>();
    var fileCalls = 0;
    var thumbnailCalls = 0;
    final source = PhotoManagerSource(
      availabilityTimeout: const Duration(milliseconds: 20),
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) => pending.future,
      fileLookup: (_) async {
        fileCalls++;
        return File('/tmp/local-reels-never');
      },
      thumbnailLookup: (_, _, _) async {
        thumbnailCalls++;
        return Uint8List(1);
      },
    );

    expect(await source.fileFor('a'), isNull);
    expect(await source.thumbnailFor('a', width: 160, height: 160), isNull);
    expect(fileCalls, 0);
    expect(thumbnailCalls, 0);
  });

  test('unavailable and missing assets never attempt retrieval', () async {
    var fileCalls = 0;
    var thumbnailCalls = 0;
    var available = false;
    final source = PhotoManagerSource(
      assetLookup: (id) async => id == 'missing' ? null : _asset(id),
      localAvailability: (_) async => available,
      fileLookup: (_) async {
        fileCalls++;
        return null;
      },
      thumbnailLookup: (_, _, _) async {
        thumbnailCalls++;
        return Uint8List(1);
      },
    );

    expect(await source.fileFor('missing'), isNull);
    expect(
      await source.thumbnailFor('missing', width: 160, height: 160),
      isNull,
    );
    expect(await source.fileFor('a'), isNull);
    expect(await source.thumbnailFor('a', width: 160, height: 160), isNull);
    expect(fileCalls, 0);
    expect(thumbnailCalls, 0);

    available = true;
    expect(await source.fileFor('a'), isNull);
    expect(fileCalls, 1);
  });

  test('availability errors fail closed', () async {
    var fileCalls = 0;
    var thumbnailCalls = 0;
    final source = PhotoManagerSource(
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => throw StateError('permission'),
      fileLookup: (_) async {
        fileCalls++;
        return null;
      },
      thumbnailLookup: (_, _, _) async {
        thumbnailCalls++;
        return null;
      },
    );

    expect(await source.fileFor('a'), isNull);
    expect(await source.thumbnailFor('a', width: 160, height: 160), isNull);
    expect(fileCalls, 0);
    expect(thumbnailCalls, 0);
  });

  test('file retrieval returns null on timeout or failure', () async {
    final pending = Completer<File?>();
    final source = PhotoManagerSource(
      fileTimeout: const Duration(milliseconds: 20),
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      fileLookup: (_) => pending.future,
    );
    expect(await source.fileFor('a'), isNull);

    final failing = PhotoManagerSource(
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      fileLookup: (_) async => throw const FileSystemException('gone'),
    );
    expect(await failing.fileFor('a'), isNull);
  });

  test('thumbnail retrieval returns null on timeout or failure', () async {
    final pending = Completer<Uint8List?>();
    final source = PhotoManagerSource(
      thumbnailTimeout: const Duration(milliseconds: 20),
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) => pending.future,
    );
    expect(await source.thumbnailFor('a', width: 160, height: 160), isNull);

    final failing = PhotoManagerSource(
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) async => throw StateError('decoder'),
    );
    expect(await failing.thumbnailFor('a', width: 160, height: 160), isNull);
  });

  test('caches thumbnails and deduplicates concurrent requests', () async {
    final pending = Completer<Uint8List?>();
    var assetCalls = 0;
    var thumbnailCalls = 0;
    final bytes = Uint8List.fromList([1, 2, 3]);
    final source = PhotoManagerSource(
      assetLookup: (id) async {
        assetCalls++;
        return _asset(id);
      },
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) {
        thumbnailCalls++;
        return pending.future;
      },
    );

    final first = source.thumbnailFor('a', width: 160, height: 160);
    final second = source.thumbnailFor('a', width: 160, height: 160);
    await Future<void>.delayed(Duration.zero);
    expect(assetCalls, 1);
    expect(thumbnailCalls, 1);

    pending.complete(bytes);
    expect(await first, same(bytes));
    expect(await second, same(bytes));

    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(bytes),
    );
    expect(assetCalls, 1);
    expect(thumbnailCalls, 1);
  });

  test('oversized thumbnails are returned but not cached', () async {
    var thumbnailCalls = 0;
    final bytes = Uint8List(5);
    final source = PhotoManagerSource(
      thumbnailCache: ThumbnailCache(maxEntries: 10, maxBytes: 4),
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) async {
        thumbnailCalls++;
        return bytes;
      },
    );

    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(bytes),
    );
    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(bytes),
    );
    expect(thumbnailCalls, 2);
  });

  test('invalidate clears cached thumbnails', () async {
    var thumbnailCalls = 0;
    final first = Uint8List.fromList([1]);
    final second = Uint8List.fromList([2]);
    final source = PhotoManagerSource(
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) async {
        thumbnailCalls++;
        return thumbnailCalls == 1 ? first : second;
      },
    );

    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(first),
    );
    source.invalidate();
    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(second),
    );
    expect(thumbnailCalls, 2);
  });

  test('pre-invalidation loads cannot repopulate the cache', () async {
    final firstPending = Completer<Uint8List?>();
    final secondPending = Completer<Uint8List?>();
    final oldBytes = Uint8List.fromList([1]);
    final newBytes = Uint8List.fromList([2]);
    var thumbnailCalls = 0;
    final source = PhotoManagerSource(
      assetLookup: (id) async => _asset(id),
      localAvailability: (_) async => true,
      thumbnailLookup: (_, _, _) {
        thumbnailCalls++;
        return thumbnailCalls == 1 ? firstPending.future : secondPending.future;
      },
    );

    final oldRequest = source.thumbnailFor('a', width: 160, height: 160);
    await Future<void>.delayed(Duration.zero);
    source.invalidate();
    final newRequest = source.thumbnailFor('a', width: 160, height: 160);
    await Future<void>.delayed(Duration.zero);
    expect(thumbnailCalls, 2);

    secondPending.complete(newBytes);
    expect(await newRequest, same(newBytes));

    firstPending.complete(oldBytes);
    expect(await oldRequest, same(oldBytes));

    expect(
      await source.thumbnailFor('a', width: 160, height: 160),
      same(newBytes),
    );
    expect(thumbnailCalls, 2);
  });
}
