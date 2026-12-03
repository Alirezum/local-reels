import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/services/discovery/selection.dart';

class _FixedRandom implements Random {
  const _FixedRandom();

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.5;

  @override
  int nextInt(int max) => 0;
}

SelectionItem _item(String id, {int views = 0, int watchedMs = 0}) {
  return SelectionItem(assetId: id, views: views, watchedMs: watchedMs);
}

void main() {
  group('discoveryWeight', () {
    test('matches the normative numeric vectors', () {
      expect(discoveryWeight(views: 0, watchedMs: 0), 1.0);
      expect(discoveryWeight(views: 0, watchedMs: 300000), 0.5);
      expect(discoveryWeight(views: 1, watchedMs: 0), 0.5);
      expect(discoveryWeight(views: 1, watchedMs: 600000), 0.25);
      expect(discoveryWeight(views: 2, watchedMs: 0), closeTo(1 / 3, 1e-12));
      expect(
        discoveryWeight(views: 10, watchedMs: 3600000),
        closeTo(1 / 23, 1e-12),
      );
    });

    test('is strictly positive and decreases monotonically', () {
      final samples = <double>[];
      for (var views = 0; views < 20; views++) {
        for (final watched in [0, 5000, 300000, 3600000]) {
          samples.add(discoveryWeight(views: views, watchedMs: watched));
        }
      }
      for (final weight in samples) {
        expect(weight, greaterThan(0));
        expect(weight, lessThanOrEqualTo(1.0));
      }
      expect(
        discoveryWeight(views: 0, watchedMs: 0),
        greaterThan(discoveryWeight(views: 0, watchedMs: 300000)),
      );
      expect(
        discoveryWeight(views: 1, watchedMs: 0),
        greaterThan(discoveryWeight(views: 2, watchedMs: 0)),
      );
    });
  });

  group('buildRound', () {
    test('includes every eligible item exactly once', () {
      final items = [for (var i = 0; i < 25; i++) _item('asset-$i')];
      final round = buildRound(
        items: items,
        order: FeedOrder.weighted,
        random: Random(7),
      );
      expect(round, hasLength(items.length));
      expect(round.toSet(), items.map((item) => item.assetId).toSet());
    });

    test('is deterministic for the same random draws', () {
      final items = [
        _item('a', views: 3, watchedMs: 120000),
        _item('b'),
        _item('c', views: 1, watchedMs: 60000),
      ];
      final first = buildRound(
        items: items,
        order: FeedOrder.weighted,
        random: Random(42),
      );
      final second = buildRound(
        items: items,
        order: FeedOrder.weighted,
        random: Random(42),
      );
      expect(first, second);
    });

    test('breaks exact key ties by asset id ascending', () {
      final round = buildRound(
        items: [_item('c'), _item('a'), _item('b')],
        order: FeedOrder.weighted,
        random: const _FixedRandom(),
      );
      expect(round, ['a', 'b', 'c']);
    });

    test('never-watched items come first over a heavily watched item', () {
      final round = buildRound(
        items: [
          _item('heavy', views: 1000000, watchedMs: 60000000),
          _item('fresh-a'),
          _item('fresh-b'),
        ],
        order: FeedOrder.weighted,
        random: Random(1),
      );
      expect(round.last, 'heavy');
      expect(round, hasLength(3));
    });

    test('random order is a complete permutation', () {
      final items = [for (var i = 0; i < 10; i++) _item('id-$i')];
      final round = buildRound(
        items: items,
        order: FeedOrder.random,
        random: Random(9),
      );
      expect(round.toSet(), items.map((item) => item.assetId).toSet());
      expect(round, hasLength(10));
    });

    test('avoids repeating the last shown item at the start', () {
      final items = [_item('a'), _item('b'), _item('c')];
      for (var seed = 0; seed < 100; seed++) {
        final round = buildRound(
          items: items,
          order: FeedOrder.weighted,
          random: Random(seed),
          lastShownId: 'b',
        );
        expect(round.first, isNot('b'));
      }
    });

    test('allows the single eligible item to repeat', () {
      final round = buildRound(
        items: [_item('only')],
        order: FeedOrder.weighted,
        random: Random(3),
        lastShownId: 'only',
      );
      expect(round, ['only']);
    });

    test('returns an empty round for no items', () {
      expect(
        buildRound(
          items: const [],
          order: FeedOrder.weighted,
          random: Random(1),
          lastShownId: 'x',
        ),
        isEmpty,
      );
    });
  });
}
