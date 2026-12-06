# Tasks: Mobile Launcher Icon and Exit Guard

**Input**: Design documents from `/specs/008-mobile-icon-exit-guard/`

**Prerequisites**: plan.md, spec.md, research.md, data-model.md, contracts/

**Tests**: Included because the constitution requires automated coverage for every
behavior change. The APK build is the final deliverable of this pass.

**Organization**: Tasks are grouped by user story so each increment is independently
testable.

## Format: `[ID] [P?] [Story] Description`

- **[P]**: Can run in parallel (different files, no dependencies)
- **[Story]**: US1, US2
- Every task names an exact file path

## Path Conventions

- Flutter app: `mobile/lib/`, `mobile/test/`, `mobile/tool/`, `mobile/android/`, `mobile/ios/`
- Documentation: `specs/008-mobile-icon-exit-guard/`, `mobile/README.md`, `README.md`

---

## Phase 1: Setup

- [x] T001 Create `008-mobile-icon-exit-guard` Spec Kit artifacts in `specs/008-mobile-icon-exit-guard/`
- [x] T002 Bump the app version to `0.7.0+7` in `mobile/pubspec.yaml` and `mobile/lib/core/app_info.dart`

---

## Phase 2: Foundational

- [x] T003 [P] Add exit-guard timing and nested-route tests in `mobile/test/features/exit_guard_test.dart`
- [x] T004 [P] Add launcher asset and manifest tests in `mobile/test/assets/app_icons_test.dart`

**Checkpoint**: Failing tests describe the new contract.

---

## Phase 3: User Story 1 - Custom launcher icon (Priority: P1)

**Goal**: Replace the default Flutter artwork with the amber reel-and-play mark on
Android and iOS, including adaptive and round Android resources.

**Independent Test**: Regenerate the icons, confirm the 48dp asset is legible, confirm
the adaptive XML and manifest references resolve, and confirm every iOS size matches.

### Implementation for User Story 1

- [x] T005 [US1] Refine `mobile/tool/generate_app_icons.dart` to draw the amber reel, six windows, and linen play triangle with a supersampled PNG encoder
- [x] T006 [US1] Generate the Android density PNGs and iOS app-icon PNGs with `dart run tool/generate_app_icons.dart`
- [x] T007 [US1] Add `mobile/android/app/src/main/res/values/colors.xml`, `mipmap-anydpi-v26/ic_launcher.xml`, and `ic_launcher_round.xml`
- [x] T008 [US1] Add `android:roundIcon="@mipmap/ic_launcher_round"` to `mobile/android/app/src/main/AndroidManifest.xml`

**Checkpoint**: The launcher resolves the custom mark on legacy, round, and adaptive paths.

---

## Phase 4: User Story 2 - Double-Back exit guard (Priority: P1)

**Goal**: One Back press shows a hint; a second press within two seconds exits; pushed
routes and modals keep their normal single-Back behavior.

**Independent Test**: Pump `ExitGuard` at the root, send one Back, verify the hint and
zero exits; send a second Back, verify one exit; wait out the window and verify the
hint returns instead of exiting; push a route and verify one Back pops it without
exiting.

### Implementation for User Story 2

- [x] T009 [US2] Add `ExitGuard` in `mobile/lib/widgets/exit_guard.dart` using `PopScope`, a two-second timer, the themed SnackBar hint, and `SystemNavigator.pop`
- [x] T010 [US2] Wrap `MaterialApp.home` in `ExitGuard` in `mobile/lib/app.dart`

**Checkpoint**: A single Back press never exits the app from the root.

---

## Phase 5: Polish

- [x] T011 Run `dart format`, `flutter analyze --no-pub`, and the full `flutter test --no-pub` suite
- [x] T012 Build `dist/local-reels-0.7.0.apk`, verify version/permissions, and compute SHA-256
- [x] T013 Update `mobile/README.md`, root `README.md`, and this spec with behavior, version, and validation
- [x] T014 Commit atomically on `008-mobile-icon-exit-guard`, merge to `main`, and report the APK path/hash

---

## Dependencies & Execution Order

- T001–T002 start the feature.
- T003–T004 can run in parallel and should fail before implementation.
- T005–T008 deliver the icon story.
- T009–T010 deliver the exit story.
- T011–T014 are the final validation and delivery gates.

## Implementation Strategy

Ship the icon and the exit guard as one focused mobile pass. Both are independent of
the data layer, so the full suite and the release APK are the only integration gates.

---

## Validation (2026-12-06)

- `dart format lib test tool` clean.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub`: 175 tests passed, including the new exit-guard timing,
  nested-route/modal, and launcher asset/manifest suites.
- APK: `dist/local-reels-0.7.0.apk`, version `0.7.0+7`, minSdk 29, target 36, no
  `INTERNET` permission. SHA-256:
  `7836bcee9119bbfb39f48b64c712304135ced3b809e1c93bfff8e41ffd44c060`.
- The APK resolves `mipmap/ic_launcher` to the adaptive XML (`res/BW.xml`) and
  contains `mipmap/ic_launcher_foreground`, `mipmap/ic_launcher_round`, and the
  `ic_launcher_background` color. The manifest declares both `android:icon` and
  `android:roundIcon`.
- The release build used cached Gradle artifacts plus the local Flutter Maven mirror
  for the `io.flutter` engine jars; the mirror was stopped after the build.
- Manual phone checks remain pending because no emulator or physical device is
  available in this environment: adaptive/round launcher masks, hardware Back and
  gesture Back, TalkBack announcement, and large-text wrapping.
- The app has no visible "Exit" button; the system Back button and back gesture are
  the exit affordance guarded by this feature.
