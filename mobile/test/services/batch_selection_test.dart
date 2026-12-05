import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/services/batch/batch_selection.dart';

void main() {
  group('pickBatchIds', () {
    const pool = ['a', 'b', 'c', 'd', 'e'];

    test('returns an empty list for an empty pool or non-positive size', () {
      expect(pickBatchIds(pool: const [], size: 3, random: Random(1)), isEmpty);
      expect(pickBatchIds(pool: pool, size: 0, random: Random(1)), isEmpty);
      expect(pickBatchIds(pool: pool, size: -2, random: Random(1)), isEmpty);
    });

    test('takes the whole pool when size exceeds it', () {
      final ids = pickBatchIds(pool: pool, size: 99, random: Random(1));
      expect(ids, hasLength(5));
      expect(ids.toSet(), pool.toSet());
    });

    test('selects without replacement and preserves the returned order', () {
      final random = Random(7);
      final ids = pickBatchIds(pool: pool, size: 3, random: random);
      expect(ids, hasLength(3));
      expect(ids.toSet(), hasLength(3));
      expect(ids.every(pool.contains), isTrue);
      expect(pickBatchIds(pool: pool, size: 3, random: Random(7)), ids);
    });

    test('drops blank and duplicate pool entries', () {
      final ids = pickBatchIds(
        pool: const ['a', '', 'a', 'b', 'b'],
        size: 5,
        random: Random(2),
      );
      expect(ids.toSet(), {'a', 'b'});
      expect(ids, hasLength(2));
    });
  });

  group('pickAdditionalId', () {
    const pool = ['a', 'b', 'c'];

    test('never returns a stored ID', () {
      final id = pickAdditionalId(
        pool: pool,
        exclude: const {'a', 'b'},
        random: Random(4),
      );
      expect(id, 'c');
    });

    test('returns null when every candidate is stored', () {
      expect(
        pickAdditionalId(
          pool: pool,
          exclude: const {'a', 'b', 'c'},
          random: Random(4),
        ),
        isNull,
      );
      expect(
        pickAdditionalId(pool: const [], exclude: const {}, random: Random(4)),
        isNull,
      );
    });

    test('is reproducible for a seeded random', () {
      String? pick() =>
          pickAdditionalId(pool: pool, exclude: const {}, random: Random(11));
      expect(pick(), pick());
    });

    test('ignores blank and duplicate candidates', () {
      expect(
        pickAdditionalId(
          pool: const ['a', '', 'a'],
          exclude: const {},
          random: Random(1),
        ),
        'a',
      );
    });
  });
}
