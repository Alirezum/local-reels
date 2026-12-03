import 'dart:math' as math;

enum FeedOrder {
  weighted,
  random;

  String get label =>
      this == FeedOrder.weighted ? 'Less watched first' : 'Random';

  String get shortLabel => this == FeedOrder.weighted ? 'Weighted' : 'Random';
}

class SelectionItem {
  const SelectionItem({
    required this.assetId,
    required this.views,
    required this.watchedMs,
  });

  final String assetId;
  final int views;
  final int watchedMs;
}

/// Normative weight from `contracts/discovery-selection.md`.
///
/// `1 / (1 + views + watchedMinutes / 5)`. Never-watched media has weight 1.0,
/// the maximum.
double discoveryWeight({required int views, required int watchedMs}) {
  final watchedMinutes = watchedMs / 60000.0;
  return 1.0 / (1.0 + views + watchedMinutes / 5.0);
}

/// Builds one complete round. Every eligible item appears exactly once. When
/// [lastShownId] is provided and more than one item is eligible, it is not the
/// first item of the new round.
List<String> buildRound({
  required List<SelectionItem> items,
  required FeedOrder order,
  required math.Random random,
  String? lastShownId,
}) {
  if (items.isEmpty) {
    return const [];
  }
  final ordered = switch (order) {
    FeedOrder.weighted => _weightedOrder(items, random),
    FeedOrder.random => _randomOrder(items, random),
  };
  if (lastShownId != null &&
      ordered.length > 1 &&
      ordered.first == lastShownId) {
    final swapIndex = ordered.indexWhere((id) => id != lastShownId);
    if (swapIndex > 0) {
      final first = ordered[0];
      ordered[0] = ordered[swapIndex];
      ordered[swapIndex] = first;
    }
  }
  return ordered;
}

List<String> _weightedOrder(List<SelectionItem> items, math.Random random) {
  final keyed = <({String id, double key})>[];
  for (final item in items) {
    final clamped = random.nextDouble().clamp(1e-12, 1.0);
    final weight = discoveryWeight(
      views: item.views,
      watchedMs: item.watchedMs,
    );
    keyed.add((id: item.assetId, key: -math.log(clamped) / weight));
  }
  keyed.sort((a, b) {
    final byKey = a.key.compareTo(b.key);
    return byKey != 0 ? byKey : a.id.compareTo(b.id);
  });
  return keyed.map((entry) => entry.id).toList();
}

List<String> _randomOrder(List<SelectionItem> items, math.Random random) {
  final ids = items.map((item) => item.assetId).toList();
  ids.shuffle(random);
  return ids;
}
