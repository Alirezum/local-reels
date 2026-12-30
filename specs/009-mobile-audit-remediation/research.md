# Research: Mobile Audit Remediation

**Feature**: `009-mobile-audit-remediation`

## 1. Playback failure attribution and async races

**Decision**: Give `ReelPage` a monotonically increasing initialization token and
capture the item identity for each initialization/control operation. Stale
completions dispose their controllers and never update state or report errors.
A failure marks the page failed locally, and reporting to the feed/batch is
deferred until the page is both active and foregrounded and happens at most once
per page instance. The reported item is captured at failure time. Playback and
visibility calls are wrapped so platform errors become page failures instead of
unhandled asynchronous exceptions.

**Rationale**: `PageView.builder` keeps neighboring pages mounted. A failing
preloaded page must not call `markBrokenAndSkip()` for whichever item happens to
be current, nor may a delayed `fileFor`/`initialize` completion attach an old
video to a new item. Deferring the callback keeps offscreen errors silent until
the viewer actually reaches that page.

**Alternatives considered**:

- Remove `PageView` preloading: changes UX/performance and does not fix delayed
  initialization after item changes.
- Report immediately with the captured item but have the screen ignore inactive
  pages: still triggers broken-row writes for media the viewer never reached and
  loses the visible skip feedback.
- Add a separate error-reporting service: overkill; the page already owns the
  lifecycle of its controller.

## 2. Broken-item recovery

**Decision**: Add `MediaRepository.clearBrokenForSource(sourceId)` and call it
from `MediaIndexer.index` only after the last page and
`markMissingUnavailable` complete. Keep the existing `modified_at` recovery in
`upsertAll`.

**Rationale**: The media-source contract says a full rescan clears broken flags
while an interrupted scan must not. `upsertAll` runs page by page before a scan
is known complete, so clearing there would make partial scans destructive. A
single source-scoped update at the end is simple and matches existing index
transaction semantics.

**Alternatives considered**:

- Clear per item in `upsertAll` regardless of modification time: breaks
  interrupted-scan safety and retries broken media every scan.
- Clear when feed loads: no scan boundary and would retry every round.

## 3. Local-only media access and thumbnail cache

**Decision**: Tighten `isLocallyAvailable` timeouts to return `false` (unavailable),
and apply it before both `fileFor` and `thumbnailFor` retrieval. Bound asset/file
and thumbnail operations with timeouts that return `null` on timeout or error.
Replace the ad-hoc thumbnail map with a `ThumbnailCache` bounded to 80 entries and
32 MiB, using `LinkedHashMap` LRU eviction (recency refreshed on hits), plus an
in-flight future map keyed by `assetId:width:height` to deduplicate concurrent
requests. A single image larger than the byte budget is returned but not cached.
`PhotoManagerSource.invalidate()` clears paths, counts, thumbnail entries, and
in-flight keys; a cache generation prevents an invalidated load from re-caching
stale bytes.

**Rationale**: The previous timeout fallback `true` contradicted the offline
promise, and the cache only cleared after overflowing 80 entries while allowing a
single entry to be fetched concurrently many times. Failing closed plus bounded
memory and request deduplication keeps browsing responsive and offline-safe.

**Residual platform limitation**: `photo_manager` 3.12.0's iOS implementation
sets `PHImageRequestOptions.networkAccessAllowed = YES` for retrieval in places.
The Dart plugin API used here does not expose an option to disable that network
path directly. Dart-side local-availability gating, short availability timeout,
and bounded retrieval timeouts are the enforceable boundary; real iCloud-only
asset behavior remains a documented manual device check.

**Alternatives considered**:

- Add a new caching package: unnecessary; `dart:collection` suffices.
- Clear the whole cache on limit overflow: loses hot assets and causes churn.
- Remove caching: repeated builds request thumbnails continuously.

## 4. Permission and rescan lifecycle

**Decision**: Make onboarding and the permission gate `WidgetsBindingObserver`s
that query current permission without prompting on `resumed` (and after opening
system settings), with request-version guards so stale queries cannot overwrite
newer state. Make the app root a lifecycle observer: on resume with a configured
source, verify current permission; denied shows the gate while preserving stored
history and flags; granted/updated persists the new scope and enqueues a rescan.
Serializes rescans with an in-flight flag and a single latest queued request, so
requests made during indexing run after the current scan instead of overlapping
or being dropped. Remove the feed screen's unconditional resume rescan because
the root now owns permission-gated rescans.

**Rationale**: The OS settings return path does not reliably complete the
platform call, and a revoked permission cannot be handled by a rescan alone.
Queueing prevents overlapping indexers from racing over the same rows and UI.

**Alternatives considered**:

- Keep rescan in `FeedScreen`: cannot handle permission revocation at the root
  and can overlap with root-triggered scans.
- Allow overlapping scans: duplicate platform paging work and last-writer-wins
  races on scan completion.

## 5. Filter mutation serialization

**Decision**: Apply filter state optimistically and synchronously on tap, then
serialize persistence plus reload operations through a future chain. Invalidate
in-flight loads as soon as a filter changes, and add a load-version guard to
`FeedController.load` so stale async results (from filters, rescans, order, or
privacy changes) are discarded. `/` options carry `includesSubfolders` computed
from normalized album paths; the subfolder phrase appears only for folders with
at least one nested descendant (not flat folders or root).

**Rationale**: Rapid taps previously started overlapping saves and reloads whose
completion order could overwrite newer filter/round state. Serializing writes in
tap order and rejecting stale loads gives deterministic final state, while
truthful wording avoids misleading folder rows.

**Alternatives considered**:

- Disable controls while saving: feels broken under rapid taps and does not fix
  stale load races from other triggers.
- Debounce taps: loses intentional sequential toggles and changes interaction.

## 6. Batch actions, rollover, and dashboard/hidden fixes

**Decision**: Guard batch favorite/hide/broken actions with `_busy`, catch
persistence errors, roll back optimistic favorite state (or skip removal for
hide/broken), and surface `actionError`. Key broken-skip by asset ID. Add a
`checkDayRollover()` controller method called on screen resume and from the
existing second timer so a new local date reloads today's batch/previous state.
Remove the duplicate `ListenableBuilder` and rely on the existing manual listener
with `setState`. Use shared `formatClock` for feed and batch durations. Show one
total-views dashboard card, and render a visible error/retry banner above last
good stats when refresh fails. Make hidden thumbnails stateful per item/source
and guard restore with per-item busy state plus error SnackBar.

**Rationale**: These are local inconsistencies that mislead the user or leak
async errors. Each fix reuses existing state/controllers without new storage.

**Alternatives considered**:

- Add dashboard auto-retry: hides the failure and complicates request state.
- Persist per-item batch busy flags: unnecessary ephemeral UI state.

## 7. Accessibility, privacy sheet, and launch surfaces

**Decision**: Expose a feed media semantic label with item type/name and
playing/paused/failed state; videos have a semantic tap action with play/pause
hint while photos are not buttons. Make the onboarding privacy sheet a
height-constrained `SingleChildScrollView`. Change Android launch/normal themes
and drawables to the `#0C0B0A` color in both light and night resource sets, and
set the iOS storyboard background to the same RGB values.

**Rationale**: Assistive technology needs state and action; small screens/large
text must reach the acknowledge button without overflow; white launch flashes
break the cinema-dark visual system.

**Alternatives considered**:

- Fixed image splash: adds assets and still needs dark backgrounds.
- Custom semantics only on labels: loses actionable play/pause for TalkBack.

## 8. Test strategy

**Decision**: Add/update focused tests per layer:

- Repository/indexer tests for complete vs interrupted scan broken recovery.
- `ThumbnailCache` unit tests for count/byte LRU, hit refresh, oversized bytes;
  `PhotoManagerSource` tests with injected asset/loader callbacks for local
  availability fail-closed, timeouts, cache hits, invalidation, and single-flight.
- Widget/controller tests for `ReelPage` offscreen failure deferral, stale init,
  and semantics using a fake photo source/video? ReelPage video player uses
  platform channel; test widget semantics/photo path and error paths that occur
  before `VideoPlayerController` creation (fileFor returns null) to cover failure
  attribution without platform channels. Use state-inspection via callbacks.
- Onboarding/gate lifecycle tests with fake `PhotoManagerSource` overriding
  current permission/albums; app-level permission/rescan tests via injectable
  dependencies or extracted queue logic.
- Feed controller tests with delayed repositories/completers for filter order,
  stale load discard, keyed broken skip.
- Batch controller/screen tests with failing repositories and fake clock for
  guarded writes, rollback/errors, keyed skip, day rollover, duration formatting.
- Dashboard failing-repository refresh test; hidden counting/failing tests.
- Static launch-resource tests and privacy-sheet small-viewport/large-text test.

**Rationale**: Tests run fully offline without device channels, while remaining
behavior (real iCloud-only assets, hardware/gesture Back, launcher masks,
TalkBack, real seeking) stays in manual verification.
