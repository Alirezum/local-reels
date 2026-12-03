# Implementation Plan: Native Offline Reels App

**Branch**: `003-native-reels-mvp` | **Date**: 2026-12-03 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/003-native-reels-mvp/spec.md`

## Summary

Build a new Flutter app in `mobile/` that runs entirely on the phone. It reads the
device photo/video library through the platform media APIs, indexes supported items
into a local SQLite database, and renders a full-screen, scroll-snapped reels feed with
the same interaction model as the web app: muted autoplay in view, pause/rewind when
out of view, tapping to pause, persistent mute, weighted or random discovery, endless
rounds, favorites, hidden items, and accurate watch tracking.

The app is a separate client. The existing Vue app, FastAPI backend, SQLite schema on
the desktop, HTTP API, and Docker deployment are untouched. No server is required at
runtime; the Android manifest will not request internet access.

This is the first release (Reels MVP). Batch mode, the dashboard, folder filters, media
moves, and server mode are out of scope.

## Design Direction

The constitution requires a short design plan before new UI. The native app inherits the
web app's visual identity rather than inventing a new one.

- **Palette**: near-black canvas `#09090E`, elevated chrome `#15151F`, primary text
  `#F5F5F7`, secondary text `#B0B0C2`, and the existing purple → pink → gold accent
  (`#9465DB`, `#FC466B`, `#F7B733`). Accents appear only on the brand mark, active
  toggles, and focus indicators; the feed itself spends no color on decoration.
- **Typography**: the platform system sans (SF Pro on iOS, Roboto on Android), 15–17 pt
  for chrome, 600–700 weight for names and counters, tabular numerals for time and
  position. No custom font dependency.
- **Layout**: edge-to-edge media with `contain` fitting on black, safe-area-aware
  chrome, 44 pt circular controls grouped for thumb reach, a minimal top row for brand
  and settings, and no persistent navigation bar over the feed. Settings and the hidden
  list use quiet grouped lists outside the immersive feed.
- **Principles**: the media is the interface; chrome recedes after a short idle; every
  action is reachable with one thumb; motion respects the system reduced-motion setting;
  contrast and touch targets meet accessibility guidance.
- **Existing reference**: `frontend/src/assets/styles.css` and `ReelItem.vue` define the
  current tokens and contain-fit behavior. The mobile theme mirrors those tokens in
  `mobile/lib/theme/app_theme.dart`.

## Technical Context

**Language/Version**: Dart 3.x on the Flutter stable channel

**Primary Dependencies**: `photo_manager` (system media library, permissions, asset
files and thumbnails), `video_player` (ExoPlayer/AVPlayer), `sqflite` (local SQLite),
`path_provider` (database path), `shared_preferences` (small preferences),
`flutter_lints` (analysis). No state-management, DI, or code-generation package.

**Storage**: SQLite in the app sandbox for media index, flags, and watch events;
`shared_preferences` for the active source, mute, and order. No server, no cloud, no
external files.

**Testing**: `flutter test` for unit and widget tests; `flutter analyze`; `dart format`
check; `integration_test` on an emulator/device for permissions, playback, and lifecycle;
manual device smoke checklist for the acceptance scenarios.

**Target Platform**: Android 10+ (API 29) and iOS 15+; portrait-first phones.

**Project Type**: Mobile app (new Flutter project at `mobile/` alongside the existing
web app and backend).

**Performance Goals**: 60 fps feed with <1% janky frames; first slide within 3 seconds
of source selection for a cached 1,000-item library; 10,000-item indexing in under
30 seconds on a mid-range device; at most three live video controllers at once.

**Constraints**: Fully offline; no Android `INTERNET` permission; read-only media
access; no changes to `frontend/`, `backend/`, the HTTP API, or the desktop database;
watch data retained when media disappears; 5-second flush tolerance.

**Scale/Scope**: One user and one active source per device; libraries up to 10,000+
items; 4 primary screens (onboarding, feed, settings, hidden list) plus system pickers.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Gate | Status |
|-----------|------|--------|
| I. Local-First and Private by Default | Offline-only app; no accounts, cloud, telemetry, or network calls; Android manifest omits `INTERNET` | PASS |
| II. Filesystem and Data Containment | Media is read-only; the app never moves or deletes user files; all state stays in the app sandbox; iCloud-only assets are skipped, never fetched | PASS |
| III. Accurate Analytics, Data Durability, and Stable Selection | Watch tracking and the 30-second view gap are preserved exactly. Weighted selection is reimplemented on-device, which is a second implementation of a normative algorithm | PASS — covered by the Native Offline Adapter clause (constitution v1.3.0) and parity tests in `mobile/test/services/` |
| IV. Explicit API Contracts and Shared Core | The mobile app is a new adapter with documented local contracts. Selection and storage contracts are defined in `contracts/`; no HTTP API change | PASS — local contracts are documented; the HTTP API is unchanged |
| V. Test-First Quality and Simplicity | Pure units (weights, rounds, sessions) tested first; widget tests for feed and controls; no unnecessary packages; one new platform client | PASS |
| Frontend design clause | Design Direction above defines palette, typography, layout, and principles grounded in the existing product | PASS |

**Gate result**: PASS. The offline requirement makes a second, on-device implementation
of discovery selection and watch-session derivation unavoidable. The plan mitigates this
with two normative contracts (`contracts/discovery-selection.md`,
`contracts/watch-tracking.md`), fixed numeric test vectors, and parity tests. The MINOR
constitution amendment was approved as v1.3.0 on 2026-12-03, adding the Native Offline
Adapter clause (task T004).

## Project Structure

### Documentation (this feature)

```text
specs/003-native-reels-mvp/
├── plan.md                              # This file
├── research.md                          # Phase 0 decisions
├── data-model.md                        # Local entities and SQLite schema
├── quickstart.md                        # Build, test, and device validation guide
├── contracts/
│   ├── discovery-selection.md           # Normative weight/order/round contract
│   ├── media-source.md                  # Source, permission, indexing, identity contract
│   └── watch-tracking.md                # Playback state and watch-event contract
├── checklists/
│   └── requirements.md                  # Spec quality checklist
└── tasks.md                             # Generated by /speckit.tasks
```

### Source Code (repository root)

```text
mobile/                                  # NEW Flutter application
├── lib/
│   ├── main.dart                        # Entry point and dependency wiring
│   ├── app.dart                         # MaterialApp, theme, startup gate
│   ├── theme/app_theme.dart             # Tokens mirroring the web palette
│   ├── core/
│   │   ├── clock.dart                   # Injectable clock for tests
│   │   └── ids.dart                     # Stable media identity helpers
│   ├── data/
│   │   ├── db/app_database.dart         # sqflite open, schema, migrations
│   │   ├── db/migrations.dart           # Versioned local schema
│   │   ├── media/media_source.dart      # Source model and permission states
│   │   ├── media/media_repository.dart  # Index, rescan, availability, flags
│   │   ├── media/photo_manager_source.dart # Platform library adapter
│   │   ├── settings/settings_store.dart # Source, mute, order preferences
│   │   └── watch/watch_repository.dart  # Event insert and session queries
│   ├── features/
│   │   ├── onboarding/onboarding_screen.dart
│   │   ├── feed/feed_controller.dart    # Queue, active item, round transitions
│   │   ├── feed/feed_screen.dart        # PageView and lifecycle handling
│   │   ├── feed/widgets/reel_page.dart  # Video/photo page
│   │   ├── feed/widgets/feed_overlay.dart # Brand, settings, toggles, actions
│   │   ├── settings/settings_screen.dart
│   │   └── settings/hidden_screen.dart
│   └── services/
│       ├── discovery/selection.dart     # Weight formula, weighted/random order
│       ├── playback/playback_controller.dart # Active video lifecycle
│       └── watch/watch_tracker.dart     # Accrual, flush, session boundaries
├── test/
│   ├── discovery/selection_test.dart
│   ├── watch/watch_tracker_test.dart
│   ├── watch/watch_session_test.dart
│   ├── data/media_repository_test.dart
│   └── feed/feed_controller_test.dart
├── integration_test/
│   └── app_test.dart                    # Permission, feed, lifecycle smoke
├── android/                             # Generated, no INTERNET permission
├── ios/                                 # Generated, usage strings, no network
├── pubspec.yaml
├── analysis_options.yaml
└── README.md                            # Mobile build and run instructions

frontend/, backend/                      # UNCHANGED
README.md                                # MODIFIED: add mobile section
```

**Structure Decision**: A separate `mobile/` Flutter project keeps the web build and
Python environment untouched, matches the "separate native client" decision, and gives
the mobile app its own toolchain and release cadence. The web app remains the reference
for product behavior; the mobile app is not a wrapper.

## Phase 0: Research

See [research.md](./research.md). Key decisions: Flutter and platform media APIs,
`photo_manager` for the library, `video_player` for playback, `sqflite` for storage,
plain `ChangeNotifier` controllers, platform asset IDs as identity, full-library rounds,
and a normative port of the existing weight and watch-session contracts.

## Phase 1: Design & Contracts

- [data-model.md](./data-model.md) defines `media_items`, `watch_events`, preferences,
  derived sessions, and migration rules.
- [contracts/discovery-selection.md](./contracts/discovery-selection.md) defines the
  weight formula, exponential-race ordering, random order, eligibility, and round rules.
- [contracts/watch-tracking.md](./contracts/watch-tracking.md) defines play states,
  flush cadence, event shape, and the 30-second view gap.
- [contracts/media-source.md](./contracts/media-source.md) defines source selection,
  permission states, indexing, identity, and rescan semantics.
- [quickstart.md](./quickstart.md) defines the build/test flow and the device smoke
  checklist.

## Complexity Tracking

| Violation | Why Needed | Simpler Alternative Rejected Because |
|-----------|------------|-------------------------------------|
| Discovery selection is reimplemented in Dart (Principle III) | The app must work with no server, so it cannot call the Python implementation | A thin client to the FastAPI server was rejected because it requires a running computer and network, violating the offline MVP decision and the local-first promise |
| Watch-session derivation is reimplemented in Dart (Principle III) | The phone must record and retain history offline, including while the desktop is unavailable | Storing raw events without sessions would force the future dashboard to duplicate the logic anyway; server-side aggregation is unavailable offline |
| A second UI technology (Flutter) is added (Technology Constraints) | The user chose a native app; the existing Vue UI cannot be compiled into a native app | Wrapping the Vue app in a WebView (Capacitor) was rejected by the user; a PWA was also rejected |
| A new local storage contract exists (Principle IV) | The mobile app needs an on-device index and watch store with no server | Reusing the desktop SQLite file is impossible across devices and would require file sync, an explicitly out-of-scope network feature |

**Mitigation**: The two behavioral contracts are normative, include fixed numeric
vectors, and are enforced by tests. Constitution v1.3.0 records the exception and the
parity requirement. The web implementation remains authoritative for shared formulas.

## Post-Design Constitution Re-Check

- Local-first: still PASS — no network permission, no external services, no telemetry.
- Containment: still PASS — read-only media, app-private database, no file deletion.
- Analytics/selection: PASS — amendment v1.3.0 adds the Native Offline Adapter clause;
  parity tests cover weights, rounds, the 30-second session gap, and the 5-second flush.
- Shared core/contracts: PASS — local contracts are documented; the HTTP API is
  unchanged.
- Test-first/simplicity: PASS — pure logic is testable without a device.

**Gate result**: PASS. The amendment (T004) was approved as v1.3.0 on 2026-12-03; all
gates pass.
