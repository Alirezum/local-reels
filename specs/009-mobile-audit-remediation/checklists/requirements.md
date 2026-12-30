# Requirements Checklist: Mobile Audit Remediation

**Feature**: `009-mobile-audit-remediation`

## Completeness

- [x] All verified audit bugs are covered by user stories and functional requirements.
- [x] Selected low-risk suggestions (thumbnail cache, wording, shared duration, launch surfaces, semantics) are included.
- [x] Device-only verification items (iCloud-only media, hardware/gesture Back, launcher masks, TalkBack, real seeking) are documented separately.
- [x] Offline/read-only/privacy constraints and no-`INTERNET` release manifest requirement are explicit.
- [x] Zero schema/dependency/web/backend/API changes are stated.
- [x] Edge cases (offscreen failures, stale init, interrupted scans, oversized thumbnails, rapid filters, write failures, midnight rollover, restore failures) are listed.
- [x] Measurable success criteria exist for every user story.

## Clarity

- [x] Each user story has prioritized value, independent test, and Given/When/Then scenarios.
- [x] Failure attribution names the failing item, not the active/current item.
- [x] Local availability timeout result is unambiguously unavailable (`false`).
- [x] Cache bounds, LRU behavior, and single-flight semantics are explicit.
- [x] Permission refresh is non-prompting on resume; rescan queue is latest-request-wins and non-overlapping.
- [x] Filter ordering and stale load rejection are separated from optimistic UI state.
- [x] Batch rollover timing and dashboard refresh error behavior are explicit.
- [x] Semantic labels/actions and launch background color (`#0C0B0A`) are exact.

## Consistency

- [x] Spec, plan, research, data model, contract, and quickstart use the same terms and file paths.
- [x] Existing contracts (media source, playback/rounds, watch tracking, feed filters, dashboard stats) are preserved or explicitly refined.
- [x] Existing actions, copy, keys, 44dp touch targets, large text, reduced motion, and stored data are preserved except explicit fixes.
- [x] Tests are specified for each fix area and include error/race paths.

## Readiness

- [x] Tasks are ordered with exact file paths and atomic commit checkpoints.
- [x] Validation gates (`dart format`, `flutter analyze --no-pub`, full `flutter test --no-pub`) are listed in tasks.
- [x] Manual device checklist covers residual limitations and UI/accessibility surfaces.
- [x] Local-only merge to `main` without pushing is included as the final delivery step.
