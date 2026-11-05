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

- [x] Feed loads and snap-scrolls one item at a time.
- [x] `↑`/`↓` navigate; `Space` toggles playback; `←`/`→` seek 5 seconds.
- [x] `m` mutes/unmutes and the preference survives reload.
- [x] `r` rotates the active item.
- [x] `s` toggles weighted/random order and rebuilds the queue.
- [x] Favorite (heart) toggles optimistically and persists after reload.
- [x] Block (🚫) removes the item and keeps the feed usable.
- [x] Move (folder menu) moves the active item, keeps the feed position, and updates
  history.
- [x] Folder filters and favorites-only mode rebuild the feed correctly.
- [x] Appending near the end does not duplicate the active slide or jump the scroll.
- [x] A broken/undecodable file is skipped and the feed continues.
- [x] Empty library shows the existing empty state.

### `/batch` — Daily batch

- [x] First visit shows the setup phase; creating a batch enters the feed.
- [x] Returning with an existing batch enters the feed directly.
- [x] Continuing a previous batch works when no batch exists for today.
- [x] The batch bar shows the correct position (`n/total`) and scope label.
- [x] Add-random inserts new items near the active slide.
- [x] Remove removes the active item and clamps the position.
- [x] Block removes the item and shows the empty phase when the batch becomes empty.
- [x] Move updates both the feed and the stored batch bookmark.
- [x] Long batches trim to `MAX_SLIDES` without a visible scroll jump.
- [x] `↑`/`↓`, `Space`, `←`/`→`, `m`, and `r` behave as on `/`.
- [x] `s` is ignored in batch mode, as before.

### Cross-checks

- [x] No layout, spacing, color, typography, or animation changes on either view.
- [x] No new browser console errors.
- [x] No new network requests or changed request payloads.
- [x] Watch time still flushes and appears on `/dashboard`.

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
- [x] Manual smoke checklist passes for both `/` and `/batch`.
- [x] No user-visible behavior change.

**Verification note (2026-11-05)**: automated gates, diff checks, and an SSR mount
smoke passed. Browser acceptance was then run with a one-off Playwright/Chromium
runner outside the repository against the production build, with fresh media
fixtures and databases per scenario at a 1280×800 viewport:

- `/` Reels: 38 checks, including load/snap, keyboard navigation, mute persistence,
  rotation, order, favorite persistence/filter, video autoplay/pause/seek, watch
  flush, move + rotation remap, folder filter, block, append stability, and
  dashboard watch time.
- `/batch` Batch: 21 checks, including setup/create, position, ignored `s`,
  favorite/rotate/mute, add/remove, move + stored bookmark, reload, one-item empty
  phase, and refill.
- Batch continue: 6 checks, including the previous-batch choice, continue, and
  direct reload.
- Edge fixtures: broken media 9 checks, empty library 5 checks, endless batch trim
  to `MAX_SLIDES` 13 checks, and batch keyboard controls 10 checks.

All 102 browser checks passed with no console errors, page errors, or unexpected
failed API requests. Watch payloads flushed (5.1s observed in the final Reels run)
and appeared in the dashboard summary. The two views' templates from `<template>`
onward are byte-identical to `main`, so layout, spacing, color, typography, and
animation are unchanged by construction; CSS and dependency files also have no
diff.

Two pre-existing batch 404s are baseline noise, not regressions: the first-visit
`GET /api/batch`/`GET /api/batch/previous` misses, and the follow-up
`POST /api/batch/replace` after a move (`move_service` has already remapped the
stored batch). The same requests behave identically on `main`.

## Rollback

The feature is isolated to frontend JavaScript and tests. Revert the merge commit or
restore the two view files and delete the new composable/helpers/tests. No data
migration, backend change, or dependency rollback is required.
