# Contract: Batch Selection

**Feature**: `005-mobile-daily-batch`

**Implementation**: `mobile/lib/services/batch/batch_selection.dart`

All batch randomness is confined to this UI-independent module. Callers provide the
candidate IDs and a `Random`; the functions never touch Flutter widgets, plugins, or
SQLite.

## `pickBatchIds`

```dart
List<String> pickBatchIds({
  required List<String> pool,
  required int size,
  required Random random,
});
```

Rules:

1. Return an empty list when `pool` is empty or `size <= 0`.
2. Normalize `size` to `min(size, pool.length)`.
3. Select without replacement using a partial Fisher-Yates shuffle.
4. Return exactly the selected count.
5. Preserve the shuffled selection order as the batch's stored order.
6. The result contains no duplicates and every ID came from `pool`.
7. Given the same pool, size, and seeded `Random`, the result is reproducible.

## `pickAdditionalId`

```dart
String? pickAdditionalId({
  required List<String> pool,
  required Set<String> exclude,
  required Random random,
});
```

Rules:

1. Candidates are pool IDs not present in `exclude`, in pool order.
2. Return null when no candidate exists.
3. Otherwise return one candidate chosen uniformly with `random.nextInt`.

## Stability requirement

The caller stores the returned order. Rendering and reopening must use the stored
order; selection helpers must not be called again for an existing batch. Wrapping from
the last item returns to the first stored item.

## Folder scope

Callers build `pool` from `MediaRepository.eligible(source.platformId)` and, when a
folder is set, keep only items where
`matchesFolder(item.albumPath, folder)` is true. `(root)` matches only empty album
paths; a null folder means every eligible item.
