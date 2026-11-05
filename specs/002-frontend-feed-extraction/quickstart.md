# Quickstart: Frontend Feed Extraction

**Feature**: `002-frontend-feed-extraction`
**Date**: 2026-11-05

## Prerequisites

- Node.js >= 18
- The repository's frontend dependencies installed (`npm --prefix frontend install`)
- A local media directory with a few playable videos and at least one image
- Optional: `ffprobe` for durations, as in normal development

## Automated Verification

Run from the repository root:

```bash
npm --prefix frontend test
npm --prefix frontend run build
uv run pytest
uv run ruff check .
```

Expected:

- All existing frontend tests pass.
- All backend tests pass (the backend is unchanged), including the route-delegation
  guard.
- `ruff` passes.
- The production build succeeds.

## Focused Feed Tests

```bash
node --test frontend/tests/feed-session.test.js
```

Expected: characterization and composable tests for queue keys, append threshold, trim,
active-index adjustment, scroll compensation, broken-media filtering, removal/rebinding,
reset, and disposal all pass.

## Manual Smoke Checklist

Start the app:

```bash
uv run python -m backend
# or, for hot reload:
# uv run uvicorn backend.app.main:app --reload --port 8000
```

Open `http://127.0.0.1:8000`.

### `/` — Reels feed

- [ ] Feed loads and snap-scrolls one item at a time.
- [ ] `↑`/`↓` navigate; `Space` toggles playback; `←`/`→` seek 5 seconds.
- [ ] `m` mutes/unmutes and the preference survives reload.
- [ ] `r` rotates the active item.
- [ ] `s` toggles weighted/random order and rebuilds the queue.
- [ ] Favorite (heart) toggles optimistically and persists after reload.
- [ ] Block (🚫) removes the item and keeps the feed usable.
- [ ] Move (folder menu) moves the active item, keeps the feed position, and updates
  history.
- [ ] Folder filters and favorites-only mode rebuild the feed correctly.
- [ ] Appending near the end does not duplicate the active slide or jump the scroll.
- [ ] A broken/undecodable file is skipped and the feed continues.
- [ ] Empty library shows the existing empty state.

### `/batch` — Daily batch

- [ ] First visit shows the setup phase; creating a batch enters the feed.
- [ ] Returning with an existing batch enters the feed directly.
- [ ] Continuing a previous batch works when no batch exists for today.
- [ ] The batch bar shows the correct position (`n/total`) and scope label.
- [ ] Add-random inserts new items near the active slide.
- [ ] Remove removes the active item and clamps the position.
- [ ] Block removes the item and shows the empty phase when the batch becomes empty.
- [ ] Move updates both the feed and the stored batch bookmark.
- [ ] Long batches trim to `MAX_SLIDES` without a visible scroll jump.
- [ ] `↑`/`↓`, `Space`, `←`/`→`, `m`, and `r` behave as on `/`.
- [ ] `s` is ignored in batch mode, as before.

### Cross-checks

- [ ] No layout, spacing, color, typography, or animation changes on either view.
- [ ] No new browser console errors.
- [ ] No new network requests or changed request payloads.
- [ ] Watch time still flushes and appears on `/dashboard`.

## Diff Checks

```bash
# Backend must be untouched.
git diff --stat main -- backend/

# API client must be untouched.
git diff --stat main -- frontend/src/api.js

# CSS must be untouched.
git diff --stat main -- frontend/src/assets/styles.css

# Dependencies must be untouched.
git diff --stat main -- frontend/package.json frontend/package-lock.json
```

All four commands must produce no output.

## Definition of Done

- [x] Existing backend and frontend tests pass unchanged.
- [x] New `frontend/tests/feed-session.test.js` tests pass.
- [x] `ruff check .` passes.
- [x] Frontend production build succeeds.
- [x] No backend, API client, CSS, or dependency diff.
- [x] `ReelsView.vue` and `BatchView.vue` no longer duplicate the extracted
      feed-session state, observer, append, trim, or teardown logic.
- [ ] Manual smoke checklist passes for both `/` and `/batch`.
- [ ] No user-visible behavior change.

**Verification note (2026-11-05)**: automated gates, diff checks, and an SSR mount
smoke passed. The manual browser checklist could not be executed because no desktop
browser was attached to this session. T012/T018 and the two boxes above remain open
for a human smoke pass.

## Rollback

The feature is isolated to frontend JavaScript and tests. Revert the merge commit or
restore the two view files and delete the new composable/helpers/tests. No data
migration, backend change, or dependency rollback is required.
