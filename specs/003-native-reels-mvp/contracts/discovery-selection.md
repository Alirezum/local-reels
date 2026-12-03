# Contract: Discovery Selection

**Feature**: `003-native-reels-mvp` | **Status**: Normative

This contract defines how the mobile app orders eligible media. The Python
implementation in `backend/app/weights.py` remains authoritative for the web app; the
Dart implementation MUST produce the same weights and the same ordering semantics for
the same inputs and the same random draws.

## Inputs

A selection pass receives:

- `items`: eligible media IDs with derived `views` (integer) and `watched_ms`
  (integer), both non-negative.
- `order`: `weighted` or `random`.
- `random`: a uniform source in `[0, 1)`. Production uses a cryptographically seeded
  generator; tests inject a deterministic generator.
- `last_shown_id`: the ID of the last item shown in the previous round, or null on the
  first round.

Eligibility is defined by `contracts/media-source.md`: the active source, available,
not hidden, and not broken.

## Weight

For each item:

```text
watched_minutes = watched_ms / 60000
weight          = 1 / (1 + views + watched_minutes / 5)
```

- A never-watched item has `views = 0` and `watched_ms = 0`, so `weight = 1.0`, the
  maximum possible weight.
- Weight is strictly positive and strictly decreases as views or watched time grows.
- Watched time is derived from the event log using the 30-second session rule in
  `contracts/watch-tracking.md`; it is not a stored counter.

### Numeric vectors

| views | watched_ms | watched_minutes | weight |
|-------|------------|-----------------|--------|
| 0 | 0 | 0 | 1.0 |
| 0 | 300000 | 5 | 0.5 |
| 1 | 0 | 0 | 0.5 |
| 1 | 600000 | 10 | 0.25 |
| 2 | 0 | 0 | 0.333333… |
| 10 | 3600000 | 60 | 1/23 ≈ 0.043478… |

## Weighted ordering: exponential race

For each item draw `u` uniformly from `(0, 1]` and compute:

```text
key = -ln(u) / weight
```

Sort ascending by `key`; break exact ties by `asset_id` ascending. This is the
exponential-race form of weighted sampling without replacement: the first item is
chosen with probability proportional to its weight, and each subsequent position is
chosen proportionally from the remaining items. It gives every eligible item exactly
one position in the round.

Implementation notes:

- Draw exactly one `u` per item per round.
- Clamp `u` to `[1e-12, 1.0]` before `ln` to avoid infinities.
- Do not sort by weight alone; that would make the order deterministic and would not
  match the web app.

## Random ordering

Use a Fisher-Yates shuffle with the injected random source. Every permutation of the
eligible items MUST be equally likely. Ties do not apply because positions are
explicit.

## Rounds

A round contains every eligible item exactly once.

- Build a round at startup, after the first index batch, when the source changes, when
  the order changes, after a rescan that changes eligibility, and when the user swipes
  past the last item.
- At the end of a round, build the next round. If more than one item is eligible, the
  first item of the new round MUST NOT be `last_shown_id`. If the only eligible item is
  `last_shown_id`, it is allowed.
- Hiding the active item removes it from the current round immediately. It MUST NOT
  re-enter the current round.
- Favoriting does not change eligibility or order.
- An empty eligible set produces an empty round; the UI shows the empty state.

## Determinism and tests

- Given the same items, stats, order, and random draws, the output order MUST be
  identical.
- Unit tests MUST cover the numeric vectors, the never-watched maximum, monotonicity,
  tie-breaking, round completeness, the no-immediate-repeat rule, and the single-item
  exception.
- The Dart implementation MUST be compared against the Python formula with the same
  vectors before release. A drift is a contract violation, not a tuning change.

## Out of scope

- Seeds exposed to users.
- Per-album weighting.
- Recency boosts, favorites boosts, or any signal other than views and watched time.
