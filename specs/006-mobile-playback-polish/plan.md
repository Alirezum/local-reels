# Implementation Plan: Mobile Playback Polish and Redesign

**Branch**: `006-mobile-playback-polish` | **Date**: 2026-12-05 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/006-mobile-playback-polish/spec.md`

## Summary

Close the remaining feed, batch, and playback parity gaps in the offline Flutter app,
then apply a cohesive Sleek-assisted visual redesign. The stored daily batch set remains
authoritative; only its presentation order becomes shuffled per pass. The feed and batch
gain a dedicated end-of-round page that builds the next round/pass, and the active video
publishes position/duration to a shared progress scrubber with current/total time.

Implementation is split into:

1. Pure playback formatting and progress-state tests.
2. A shared playback scrubber and `ReelPage` position publishing.
3. A shared next-round page and feed sentinel wiring.
4. Batch per-pass shuffling, wrap, and sentinel wiring.
5. Sleek design generation, design tokens, and screen restyling.
6. Version bump, docs, tests, and a new APK.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: existing `material_ui`, `photo_manager`, `sqflite`,
`video_player`; no new runtime package. Sleek is a design-time API, not a dependency.

**Storage**: no schema change. The existing `daily_batches.asset_ids` stays in stored
order; shuffle order is in-memory only.

**Testing**: `flutter test` with `sqflite_common_ffi`; pure tests for formatting and
batch round invariants; widget tests for the scrubber, next-round page, and feed
transition with photo fixtures.

**Target Platform**: Android 10+ (minSdk 29, target 36); Flutter code remains portable
to iOS.

**Project Type**: Mobile app adapter inside a web/backend monorepo.

**Performance Goals**: Next round performs one eligible-set query and round build, the
same work as an explicit feed refresh. Progress updates are coalesced to one
`ValueNotifier` notification per player tick. The batch shuffle is O(n) over at most 500
items.

**Constraints**: Offline, no `INTERNET`, read-only media, no web/backend/API changes,
no duplicate media in the page list, one round-transition at a time.

**Scale/Scope**: Feed rounds sized by the existing discovery builder; batches up to 500
stored IDs; phones from 360×640 to 420×900 logical pixels.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- Local-first/privacy: PASS. No network, accounts, telemetry, or external calls.
- Filesystem containment: PASS. No media writes; no schema changes.
- Accurate analytics/durability/stable selection: PASS WITH CHANGE. The stored batch set
  stays durable and stable; presentation order becomes intentionally shuffled to match
  the web. The change is specified, tested, and documented.
- Explicit contracts/shared core: PASS. Formatting and round rules are pure/tested;
  screens remain thin adapters; the web/API contract is untouched.
- Test-first quality/simplicity: PASS. Pure and widget tests cover the new rules without
  adding dependencies.
- Native offline adapter: PASS. Release manifest remains without `INTERNET`; media is
  read-only; state stays in private SQLite.

## Project Structure

### Documentation (this feature)

```text
specs/006-mobile-playback-polish/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
├── contracts/
│   └── playback-and-rounds.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/lib/
├── core/app_info.dart                          # version 0.4.0 (4)
├── features/feed/
│   ├── feed_screen.dart                        # sentinel + progress notifier
│   ├── feed_controller.dart                    # unchanged round rules
│   └── widgets/
│       ├── feed_overlay.dart                   # scrubber in caption chrome
│       ├── playback_scrubber.dart              # shared bar + time label
│       ├── reel_page.dart                      # publishes playback progress
│       └── round_advance_page.dart             # loading/error/retry sentinel
├── features/batch/
│   ├── batch_controller.dart                   # per-pass shuffle + wrap
│   └── batch_screen.dart                       # sentinel + scrubber
├── services/playback/playback_progress.dart    # immutable progress + formatting
├── theme/app_theme.dart                        # redesigned tokens/components
└── …                                           # settings/dashboard/onboarding restyle
mobile/test/
├── features/feed_screen_test.dart
├── features/batch_controller_test.dart
├── features/playback_progress_test.dart
└── features/round_advance_page_test.dart
```

## Phase 0: Research

See [research.md](./research.md). Decisions:

- **Next-round trigger**: a dedicated page after the last slide, rather than
  overscroll detection, so the interaction works identically with clamping and bouncing
  physics and gives loading/error feedback.
- **Progress transport**: one `ValueNotifier<PlaybackProgress?>` owned by the screen and
  updated by the active `ReelPage`; avoids rebuilding the whole page tree each tick.
- **Batch shuffling**: in-memory Fisher–Yates over the visible pool for every pass,
  with the web's swap-first rule to avoid an immediate repeat. Stored IDs do not change.
- **Redesign source**: Sleek designs are generated from a single project brief, then
  translated to Flutter tokens and widgets. The app stays offline; the design API is
  used only during development.

## Phase 1: Design

### Data model

See [data-model.md](./data-model.md). No database migrations.

### Contracts

See [contracts/playback-and-rounds.md](./contracts/playback-and-rounds.md). It defines
the progress value, the end-of-round sentinel, and batch pass invariants.

### UI approach

- Keep the dark, media-first canvas and the existing action structure.
- Use the Sleek output to refresh the type scale, spacing, control shapes, chrome, and
  settings/dashboard cards without changing navigation or behavior.
- Playback chrome: a 3 px track with a gradient fill and a compact tabular time label
  directly beneath the media caption, above the action rail's clear zone.
- The end-of-round page uses the same chrome language as the empty/loading states.
- All interactive targets remain at least 44×44 logical pixels.

## Phase 2: Implementation order

1. Playback progress model/formatting + tests.
2. Scrubber widget + tests.
3. `ReelPage` publisher and screen notifier wiring.
4. Shared next-round page + tests.
5. Feed sentinel and transition tests.
6. Batch shuffle/wrap + controller tests.
7. Batch sentinel and progress wiring.
8. Sleek generation, token application, and screen restyling.
9. Format, analyze, full test suite, APK build, docs, version bump.

## Complexity Tracking

| Change | Why needed | Simpler alternative rejected |
|---|---|---|
| Sentinel page after the last slide | Gives identical behavior on Android/iOS physics and a visible loading/error state | Overscroll thresholds behave differently and give no retry surface |
| Shuffle on open and every pass | Explicit user request to match the web | Stable order was the previous decision but is now superseded |
| Shared `ValueNotifier` for progress | One active video updates bar/time without rebuilding feed pages | Passing progress up through every page causes whole-tree rebuilds |
| Design-time Sleek call | User explicitly asked to use the installed skill | Inventing a “redesign” without the requested source would not satisfy the request |
