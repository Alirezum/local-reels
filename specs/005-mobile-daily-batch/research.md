# Research: Mobile Daily Batch

**Feature**: `005-mobile-daily-batch` | **Date**: 2026-12-05

## Decisions

### 1. Stable stored order instead of per-render shuffle

**Decision**: Store the selected IDs in their chosen order and render that order every
time the batch opens. Wrapping at the end returns to the first stored item.

**Rationale**: The constitution requires persisted daily batches to remain stable
across reloads and devices and forbids rendering from reshuffling. Randomness happens
once, during selection, and is then frozen in SQLite. This is a deliberate difference
from the web view's `shuffledRound`, which is a presentation-level shuffle.

**Alternatives considered**: Re-shuffle each round like the web view (rejected:
violates stable batch contract); shuffle with a stored seed (rejected: more state and
still needs a deterministic ordering contract).

### 2. One pure selection helper with injected randomness

**Decision**: `services/batch/batch_selection.dart` exposes `pickBatchIds` and
`pickAdditionalId`, both accepting a `Random`. The controller injects a secure random
in production and a seeded random in tests.

**Rationale**: Keeps random behavior out of the UI and testable without plugins.
Duplicates are avoided by sampling without replacement; additions exclude all stored
IDs.

**Alternatives considered**: Randomize inside the controller (rejected: harder to
test and violates the UI-independent selection rule); reuse discovery weighting
(rejected: web batch is uniform random, not weighted).

### 3. In-place schema v2 migration

**Decision**: Bump `AppDatabase.schemaVersion` to 2. `onCreate` includes
`daily_batches`; `onUpgrade` from version 1 creates the table and indexes only. Rows
are keyed by `date TEXT PRIMARY KEY`.

**Rationale**: Existing APK installs must retain media, flags, and watch history.
SQLite on Android 10 predates UPSERT, so writes use insert-or-ignore plus update, the
same pattern as `MediaRepository`.

**Alternatives considered**: Separate database (rejected: loses one-file simplicity);
dropping/recreating the database (rejected: destructive).

### 4. Local date key

**Decision**: Add `localDateKey(DateTime)` returning zero-padded `YYYY-MM-DD` from the
injected `Clock`. The controller computes the key when the batch screen loads.

**Rationale**: Matches the web's local-date batch and makes tests deterministic. A
date rollover while the screen remains open does not rewrite an existing batch.

**Alternatives considered**: UTC dates (rejected: users think in local days); using
epoch milliseconds (rejected: unreadable and harder to query previous).

### 5. Folder scope uses existing recursive matching

**Decision**: A stored folder is a top-level folder key. Eligible media is filtered
with `matchesFolder(item.albumPath, folder)`, so nested subfolders are included. An
empty/`null` folder means the whole library; `(root)` means only empty album paths.

**Rationale**: Consistent with feed filters and the fix in feature 004. Avoids a new
folder semantics implementation.

**Alternatives considered**: Re-query all albums (rejected: unnecessary and platform
dependent); prefix string matching (rejected: boundary bugs such as `DCIMX`).

### 6. Missing IDs stay in the record, leave the queue

**Decision**: Hydration only includes IDs still present in the eligible set and inside
the stored scope. Hide and playback failure remove an item from the current pool but
do not rewrite the stored ID list. Explicit Remove does rewrite it.

**Rationale**: Mirrors the web's batch render filtering and keeps hidden/broken items
recoverable. Explicit removal is the only destructive batch action.

### 7. Read-only APK: no move-to-folder action

**Decision**: Do not implement the web's move-to-folder control in the mobile batch.
The app has no write access to media and the constitution forbids moving user files.

**Rationale**: Platform storage permissions and product safety. Users still get New
set, Add random, Remove, Favorite, Hide, and Dashboard.

**Alternatives considered**: Update only the batch's album path (rejected: lies about
the file's location and breaks folder filtering).

### 8. Access from feed and Settings

**Decision**: Add a batch action to the feed's right rail and a Daily batch tile in a
new Settings "Watch" section (Dashboard remains there). Leaving the batch reloads the
feed so favorite/hide changes are reflected.

**Rationale**: Discoverability parity with the web side rail plus the user's request
that dashboard live in Settings. Returning through the same stored record is cheap.

## Environment Notes

- Flutter: `/opt/toolchains/flutter/bin/flutter`
- Android SDK: `/opt/android-sdk` (build-tools 36.0.0)
- JDK 17 at `/usr/lib/jvm/java-17-openjdk-amd64`
- Tests use `sqfliteFfiInit()` and `databaseFactoryFfi`; no device is available for
  permission/playback smoke tests.
