# Implementation Plan: Mobile Launcher Icon and Exit Guard

**Branch**: `008-mobile-icon-exit-guard` | **Date**: 2026-12-06 | **Spec**: [spec.md](./spec.md)

**Input**: Feature specification from `/specs/008-mobile-icon-exit-guard/spec.md`

## Summary

Two small, independent mobile changes:

1. Replace the default launcher artwork with a reproducible amber film-reel mark
   across Android legacy, round, adaptive, and iOS icon sets.
2. Wrap the app root in a two-second Back guard so one Back press shows a hint
   and a second press exits; pushed routes and modals keep single-Back behavior.

No schema change, no new package, no network permission, and no media writes.

## Technical Context

**Language/Version**: Dart 3.14 / Flutter 3.50.1

**Primary Dependencies**: existing `material_ui`; the icon generator uses only
`dart:convert`, `dart:io`, `dart:math`, and `dart:typed_data`.

**Storage**: unchanged. The exit guard is in-memory only.

**Testing**: `flutter test` widget tests for the exit guard and a static asset
test for icon sizes/manifest references. The release APK is the final artifact.

**Target Platform**: Android 10+ (minSdk 29, target 36); the iOS icon set is
regenerated but the behavior change is Android-focused.

**Project Type**: Mobile app adapter inside a web/backend monorepo.

**Performance Goals**: Icon generation is a one-off development command. The
exit guard adds one `PopScope`, one timer, and one SnackBar; it does no work on
the playback path.

**Constraints**: Offline, no `INTERNET`, read-only media, no web/backend/API
changes, 44dp targets, 360×640 to 420×900 support, large text, reduced motion.

**Scale/Scope**: One root route and one icon set; no persistent state.

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

- Local-first/privacy: PASS. No network, accounts, telemetry, or external calls.
- Filesystem containment: PASS. No media writes; no schema changes.
- Accurate analytics/durability/stable selection: PASS. The guard does not touch
  watch tracking or batch selection.
- Explicit contracts/shared core: PASS. The guard is a small typed widget; icon
  assets are static resources.
- Test-first quality/simplicity: PASS. Widget tests cover the exit timing and
  nested-route behavior; an asset test covers the icon set.
- Native offline adapter: PASS. Release manifest remains without `INTERNET`.

## Project Structure

### Documentation (this feature)

```text
specs/008-mobile-icon-exit-guard/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── checklists/
│   └── requirements.md
├── contracts/
│   └── ui-controls.md
└── tasks.md
```

### Source Code (repository root)

```text
mobile/
├── tool/
│   └── generate_app_icons.dart                 # reproducible PNG icon generator
├── lib/
│   ├── app.dart                                # wraps the root in ExitGuard
│   └── widgets/
│       └── exit_guard.dart                     # two-press Back guard
├── android/app/src/main/
│   ├── AndroidManifest.xml                     # standard + round icon
│   └── res/
│       ├── values/colors.xml                   # adaptive background
│       ├── mipmap-*/ic_launcher*.png           # legacy, round, foreground
│       └── mipmap-anydpi-v26/ic_launcher*.xml  # adaptive icon
├── ios/Runner/Assets.xcassets/AppIcon.appiconset/
│   └── Icon-App-*.png                          # full iOS set
└── test/
    ├── assets/app_icons_test.dart              # sizes + manifest references
    └── features/exit_guard_test.dart           # timing + nested routes
```

## Phase Plan

1. **Setup**: create `008-mobile-icon-exit-guard` Spec Kit artifacts; bump the
   app version to `0.7.0+7`.
2. **Icon**: refine `tool/generate_app_icons.dart`, generate the Android and iOS
   PNG sets, add the adaptive XML and background color, and reference the round
   icon in the manifest.
3. **Exit guard**: add `ExitGuard` using `PopScope`, a two-second timer, the
   themed SnackBar hint, and `SystemNavigator.pop`; wrap `_buildHome()`.
4. **Tests**: add the exit-guard widget tests and the icon asset/manifest test.
5. **Validation**: format, analyze, full test suite, release APK, SHA-256.
6. **Documentation**: update `mobile/README.md`, root `README.md`, and the spec
   validation notes.

## Complexity Tracking

No constitution violations. The guard is a single widget at the root route, not
a navigation framework or a persistent setting. The icon generator is a
development-only script that keeps the artwork reproducible without adding an
image dependency.
