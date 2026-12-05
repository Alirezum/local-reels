import 'dart:math';

/// Picks up to [size] unique IDs from [pool] without replacement.
///
/// The returned order is the batch's stored order and must not be reshuffled when
/// the batch is rendered again. The input order is only used to seed the shuffle.
List<String> pickBatchIds({
  required List<String> pool,
  required int size,
  required Random random,
}) {
  if (size <= 0) {
    return const <String>[];
  }
  final unique = <String>[];
  final seen = <String>{};
  for (final id in pool) {
    if (id.isEmpty || !seen.add(id)) {
      continue;
    }
    unique.add(id);
  }
  if (unique.isEmpty) {
    return const <String>[];
  }
  final count = min(size, unique.length);
  for (var i = 0; i < count; i++) {
    final j = i + random.nextInt(unique.length - i);
    final value = unique[i];
    unique[i] = unique[j];
    unique[j] = value;
  }
  return List<String>.unmodifiable(unique.take(count));
}

/// Returns one random ID from [pool] that is not in [exclude].
///
/// Returns null when every candidate is already stored in the batch.
String? pickAdditionalId({
  required List<String> pool,
  required Set<String> exclude,
  required Random random,
}) {
  final candidates = <String>[];
  final seen = <String>{};
  for (final id in pool) {
    if (id.isEmpty || exclude.contains(id) || !seen.add(id)) {
      continue;
    }
    candidates.add(id);
  }
  if (candidates.isEmpty) {
    return null;
  }
  return candidates[random.nextInt(candidates.length)];
}
