# Research: Mobile Playback Polish and Redesign

**Feature**: `006-mobile-playback-polish` | **Date**: 2026-12-05

## 1. End-of-round trigger

### Decision

Add one sentinel page after the last real slide. Reaching it calls the existing
round method and shows a loading/error state until the new round replaces the page list
and jumps to index 0.

### Rationale

- PageView cannot scroll past its last item, so a normal swipe has to be translated into
  an explicit action.
- Overscroll detection depends on platform physics (`ClampingScrollPhysics` vs
  `BouncingScrollPhysics`) and provides no natural place for a retry state.
- A sentinel keeps the gesture identical to every other swipe: one more upward swipe
  starts the next round.
- The page list is not duplicated in storage; the sentinel is a widget only.

### Alternatives considered

| Alternative | Why rejected |
|---|---|
| Accumulate rounds into a giant page list (web `append`) | Duplicates media references, makes controller indexing/actions more complex, and needs trimming for memory |
| Overscroll notifications | Inconsistent across platforms; no visible loading/error; threshold tuning is fragile |
| “Next round” button | Adds a control the web does not need; breaks the swipe flow |

### Failure handling

- Guard with an `advancing` flag so rapid swipes cannot start two loads.
- If the load fails, keep the current round and replace the sentinel with a retry action.
- A successful load increments `roundId`; the screen listener jumps to page 0.

## 2. Playback progress transport

### Decision

Each screen owns a `ValueNotifier<PlaybackProgress?>`. `ReelPage` writes the active
video's position, duration, and playing state; the overlay/caption listens with
`ValueListenableBuilder`.

### Rationale

- The player reports position frequently; rebuilding the PageView or feed screen on each
  tick would be wasteful.
- A single notifier represents “what the active page is playing,” which is exactly what
  the chrome needs.
- Photos, failed media, and unknown durations map naturally to `null`.
- The same widget serves the full feed and the daily batch.

### Alternatives considered

| Alternative | Why rejected |
|---|---|
| Lift `VideoPlayerController` into the screen | Couples the screen to media loading and breaks page-local initialization |
| `setState` in `ReelPage` for every tick | Rebuilds the media subtree and does not reach the overlay |
| Global playback service | Overkill for one active player; harder to test and dispose |

### Reset rules

- A page becoming inactive clears progress if it was the publisher.
- A screen page change clears progress before setting the new index.
- Missing/zero duration yields `null`.
- The bar is hidden for photos.

## 3. Batch pass shuffling

### Decision

Keep `daily_batches.asset_ids` in stored order. On hydrate, add, remove, or end of pass,
build a new in-memory pass with `List.shuffle(random)`, then apply the web's
`avoidRepeatFirst` swap. Passes never write to SQLite.

### Rationale

- The user explicitly asked for the web behavior: reshuffle when opening and for each
  new round.
- Persisting a shuffled order would turn presentation state into storage state and make
  reload behavior harder to reason about.
- A fresh shuffle per pass is O(n) and n ≤ 500.
- The stored set still makes “continue last time” deterministic in membership.

### Alternatives considered

| Alternative | Why rejected |
|---|---|
| Keep stable stored order | Superseded by explicit user request and web parity |
| Re-shuffle only at wrap, not on open | Web shuffles on open too; user quoted that behavior |
| Persist each pass | Adds writes, migrations, and makes the stored batch depend on viewing history |

### Invariants

- Each pass contains every visible batch item exactly once.
- Stored IDs and sizes are unchanged by paging.
- A pass with more than one item does not start with the previous pass's last item.
- A single-item pass loops to itself.
- Position is `index + 1 / pass length`.

## 4. Playback time formatting

### Decision

Port the web rule: invalid values render `--:--`; under an hour render `m:ss`; an hour or
more renders `h:mm:ss`.

### Rationale

- Matches the web's visible contract and the requested parity.
- Testable as a pure function.
- Avoids locale surprises in a media transport clock.

## 5. Redesign with the design-mobile-apps skill

### Decision

Use one Sleek project and a single brief covering the app's core screens: full-screen
feed chrome, daily batch setup/choice/feed, settings, and dashboard. Generate design
screens, fetch their HTML, and translate the visual system into Flutter tokens and
widgets. Do not add Sleek or any network client to the app.

### Rationale

- The skill is a design-time REST workflow, not a runtime dependency.
- One project keeps the free-plan project count low and keeps one style direction.
- Translating tokens instead of copying HTML preserves Flutter behavior, accessibility,
  and offline constraints.
- The app's visual language stays coherent across surfaces.

### Constraints and fallback

- Requires `SLEEK_API_KEY` via the skill's device approval flow.
- If approval is unavailable, the behavioral work ships and the redesign is recorded as
  blocked; a partial, inconsistent restyle is worse than no restyle.
- The app remains offline; no `INTERNET` permission is added.
