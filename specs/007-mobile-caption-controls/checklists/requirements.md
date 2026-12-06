# Requirements Checklist: Mobile Caption and Playback Controls

**Feature**: `007-mobile-caption-controls`

## Completeness

- [x] Paused-only compact filename behavior is specified for feed and batch.
- [x] Photo and no-transport behavior is specified.
- [x] Seek tap/drag, clamping, paused-state, and hit-area requirements are specified.
- [x] Feed shortcut removal and Settings replacement are specified.
- [x] Hidden-item preview navigation and playback are specified.
- [x] Offline/no-INTERNET and no-schema-change constraints are specified.
- [x] Edge cases and measurable success criteria are included.

## Clarity

- [x] “Playing”, “paused”, and “no transport” are distinguished.
- [x] The 44dp hit area is separate from the 2–3px visual rail.
- [x] The removed shortcuts are listed explicitly.
- [x] The hidden preview is single-item and does not change hidden state.
- [x] Each acceptance scenario has a Given/When/Then.

## Consistency

- [x] Spec, plan, data model, and contract use the same terms.
- [x] The previous “informational only” rail contract is explicitly superseded.
- [x] No web/backend/API change is implied.
- [x] No new runtime dependency or network permission is implied.
- [x] Version bump and APK deliverable are documented in tasks.

## Readiness

- [x] Implementation order is listed in `tasks.md`.
- [x] Tests are named per behavior.
- [x] Manual checks cover feed, batch, hidden preview, and seek.
- [x] Large text and 360×640 checks are included.
