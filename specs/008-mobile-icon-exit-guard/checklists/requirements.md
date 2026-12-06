# Requirements Checklist: Mobile Launcher Icon and Exit Guard

**Feature**: `008-mobile-icon-exit-guard`

## Completeness

- [x] The launcher icon mark, palette, and sizes are specified for Android and iOS.
- [x] Adaptive and round Android resources are specified.
- [x] The root Back guard, two-second window, hint copy, and exit action are specified.
- [x] Pushed-route and modal Back behavior is explicitly preserved.
- [x] Offline/no-INTERNET, no-new-dependency, and no-schema-change constraints are specified.
- [x] Edge cases and measurable success criteria are included.

## Clarity

- [x] "Root route" and "pushed route" are distinguished.
- [x] The first press, second press, and timeout are separate scenarios.
- [x] The icon safe zone and foreground scale are stated.
- [x] The exact hint copy is fixed.
- [x] Each acceptance scenario has a Given/When/Then.

## Consistency

- [x] Spec, plan, data model, and contract use the same terms.
- [x] The icon generator, adaptive XML, and manifest references agree.
- [x] No web/backend/API change is implied.
- [x] No new runtime dependency or network permission is implied.
- [x] Version bump and APK deliverable are documented in tasks.

## Readiness

- [x] Implementation order is listed in `tasks.md`.
- [x] Tests are named per behavior.
- [x] Manual checks cover the icon, adaptive mask, and double-Back flow.
- [x] Large text, TalkBack, and reduced-motion checks are included.
