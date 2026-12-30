import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/thumbnail_cache.dart';

Uint8List _bytes(int length) => Uint8List(length);

void main() {
  test('defaults to 80 entries and 32 MiB', () {
    final cache = ThumbnailCache();
    expect(cache.maxEntries, 80);
    expect(cache.maxBytes, 32 * 1024 * 1024);
    expect(cache.length, 0);
    expect(cache.totalBytes, 0);
  });

  test('evicts least-recently-used entries and refreshes hits', () {
    final cache = ThumbnailCache(maxEntries: 3, maxBytes: 1024);
    cache.put('a', _bytes(1));
    cache.put('b', _bytes(1));
    cache.put('c', _bytes(1));

    expect(cache.get('a'), isNotNull);
    cache.put('d', _bytes(1));

    expect(cache.length, 3);
    expect(cache.containsKey('a'), isTrue);
    expect(cache.containsKey('b'), isFalse);
    expect(cache.containsKey('c'), isTrue);
    expect(cache.containsKey('d'), isTrue);
  });

  test('evicts until the byte budget holds', () {
    final cache = ThumbnailCache(maxEntries: 10, maxBytes: 8);
    cache.put('a', _bytes(4));
    cache.put('b', _bytes(4));
    expect(cache.totalBytes, 8);
    expect(cache.get('a'), isNotNull);

    cache.put('c', _bytes(4));

    expect(cache.totalBytes, 8);
    expect(cache.containsKey('a'), isTrue);
    expect(cache.containsKey('b'), isFalse);
    expect(cache.containsKey('c'), isTrue);
  });

  test('replacing a key updates byte accounting', () {
    final cache = ThumbnailCache(maxEntries: 10, maxBytes: 16);
    cache.put('a', _bytes(5));
    cache.put('a', _bytes(2));

    expect(cache.length, 1);
    expect(cache.totalBytes, 2);
    expect(cache.get('a')!.length, 2);
  });

  test('ignores a single entry larger than the byte budget', () {
    final cache = ThumbnailCache(maxEntries: 10, maxBytes: 4);
    cache.put('a', _bytes(4));

    cache.put('big', _bytes(5));

    expect(cache.length, 1);
    expect(cache.totalBytes, 4);
    expect(cache.containsKey('big'), isFalse);
  });

  test('clear drops entries and resets byte accounting', () {
    final cache = ThumbnailCache(maxEntries: 10, maxBytes: 16);
    cache.put('a', _bytes(4));
    cache.put('b', _bytes(4));

    cache.clear();

    expect(cache.length, 0);
    expect(cache.totalBytes, 0);
    expect(cache.get('a'), isNull);
  });
}
