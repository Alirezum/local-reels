# Requirements Checklist: Mobile Playback Polish and Redesign

**Feature**: `006-mobile-playback-polish`

## Completeness

- [x] Feed end-of-round behavior is specified, including loading, failure, and retry.
- [x] Batch end-of-pass behavior is specified, including shuffle, wrap, and single-item.
- [x] Stored batch membership/order versus presentation order is explicit.
- [x] Playback bar and current/total time are specified.
- [x] Photo and unknown-duration behavior is specified.
- [x] Redesign scope, preserved actions, and accessibility constraints are specified.
- [x] Offline/no-INTERNET constraint is specified.
- [x] Edge cases and success criteria are measurable.

## Clarity

- [x] “Round” (feed) and “pass” (batch) are distinguished.
- [x] The sentinel page is not described as stored media.
- [x] The prior stable-order decision is explicitly superseded.
- [x] Formatting rules for playback time are exact.
- [x] Each acceptance scenario has a Given/When/Then.

## Consistency

- [x] Spec, plan, data model, and contract use the same terms.
- [x] No web/backend/API change is implied.
- [x] No new runtime dependency or network permission is implied.
- [x] Version bump and APK deliverable are documented.

## Readiness

- [x] Implementation order is listed in `tasks.md`.
- [x] Tests are named per behavior.
- [x] Manual checks cover feed, batch, progress, and redesign.
- [x] Sleek approval is identified as an external prerequisite.
