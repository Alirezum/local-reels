# Feature Specification: Mobile Launcher Icon and Exit Guard

**Feature Branch**: `008-mobile-icon-exit-guard`

**Created**: 2026-12-06

**Status**: Draft

**Input**: User description: "make a better icon for it and for exit make it to double click for exit to accidentally not click on exit; do with the spec kit this"

This feature replaces the default Flutter launcher artwork with a custom Local
Reels mark and makes leaving the app a deliberate two-step action. It does not
change the feed, playback, settings, data model, web app, backend, or HTTP API.

## User Scenarios & Testing *(mandatory)*

### User Story 1 - A launcher icon that belongs to Local Reels (Priority: P1)

A viewer looks at their home screen and sees a warm, recognisable Local Reels
icon instead of the default Flutter logo. The mark is a film reel with six
windows and a play triangle, drawn in the app's amber and linen palette on a
near-black ground. It stays legible at 48dp, works with Android's adaptive and
round masks, and uses the full iOS icon set.

**Why this priority**: The launcher icon is the first visual contact with the
app and is currently the only remaining default Flutter branding.

**Independent Test**: Regenerate the icon set, inspect the 48dp Android asset
and the 1024px iOS asset, and confirm the Android launcher resolves an adaptive
icon on API 26+ and a legacy PNG below that.

**Acceptance Scenarios**:

1. **Given** a device launcher, **When** the app is installed, **Then** the icon
   is the amber reel-and-play mark, not the Flutter logo.
2. **Given** Android 8 or newer, **Then** the launcher uses an adaptive icon with
   a near-black background and the reel foreground inside the safe zone.
3. **Given** a launcher that requests a round icon, **Then** the round resource
   is present and visually identical to the standard icon.
4. **Given** iOS, **Then** every image in the existing `AppIcon.appiconset` is
   regenerated at its declared size.
5. **Given** a 48dp icon, **Then** the reel windows and play triangle remain
   distinguishable without text or fine detail.

---

### User Story 2 - A single Back press never exits by accident (Priority: P1)

A viewer watching the feed reaches for the system Back button or back gesture.
The first press does not close the app; it shows a short "Press back again to
exit" hint and leaves playback and the current item in place. A second press
within two seconds closes the app. Waiting longer resets the guard, so a later
single press warns again.

**Why this priority**: Losing the app and the current playback position to an
accidental Back press is the reported annoyance.

**Independent Test**: Pump the guard at the root route, send one Back, and
verify the hint appears with no exit. Send a second Back within two seconds and
verify the injected exit action runs. Repeat after the window expires and verify
the hint appears again instead of exiting.

**Acceptance Scenarios**:

1. **Given** the app root, **When** the viewer presses Back once, **Then** the
   hint appears and the app remains open.
2. **Given** the hint is visible, **When** the viewer presses Back again within
   two seconds, **Then** the app exits.
3. **Given** the hint expired, **When** the viewer presses Back, **Then** the
   hint appears again and the app remains open.
4. **Given** Settings, Hidden items, the daily batch, or the dashboard is open,
   **When** the viewer presses Back once, **Then** that screen closes and the
   app does not exit.
5. **Given** a dialog or bottom sheet is open, **When** the viewer presses Back,
   **Then** only that surface closes.
6. **Given** a screen reader, **Then** the hint is announced as a normal
   transient message and does not steal focus from playback.
7. **Given** large text, **Then** the hint wraps and remains readable.

---

### Edge Cases

- The guard also applies before the feed is ready (onboarding, permission gate,
  indexing, fatal error), so a single Back cannot close the app in those states.
- A third Back after a successful second Back is irrelevant because the app is
  already closing.
- The guard is local to the root route; it must not intercept Back for pushed
  routes or modal surfaces.
- The icon foreground must remain inside Android's adaptive safe zone so masks
  do not clip the reel.
- The icon must not introduce text, network access, or a new runtime dependency.

## Requirements *(mandatory)*

### Functional Requirements

- **FR-001**: The Android launcher icon MUST be regenerated from the Local Reels
  reel-and-play mark at mdpi (48), hdpi (72), xhdpi (96), xxhdpi (144), and
  xxxhdpi (192) sizes.
- **FR-002**: Android MUST provide a legacy `ic_launcher`, a round
  `ic_launcher_round`, and an adaptive foreground, plus an `anydpi-v26` adaptive
  icon that composes the foreground over a near-black background.
- **FR-003**: `AndroidManifest.xml` MUST reference both the standard and round
  launcher resources.
- **FR-004**: Every existing iOS `AppIcon.appiconset` image MUST be regenerated
  at its declared point size, including the 1024px App Store image.
- **FR-005**: The mark MUST be a six-window film reel with a linen play triangle,
  amber gradient, and warm near-black ground; it MUST NOT contain text.
- **FR-006**: The app root MUST install a Back guard that prevents the root route
  from popping on the first Back press.
- **FR-007**: The first Back press MUST show the exact hint "Press back again to
  exit" and MUST NOT exit the app.
- **FR-008**: A second Back press within two seconds MUST exit the app through
  the platform navigation channel.
- **FR-009**: The guard MUST reset after two seconds without a second press, and
  it MUST reset after a successful exit attempt.
- **FR-010**: Pushed routes and modal surfaces MUST keep their normal single-Back
  dismissal behavior.
- **FR-011**: The hint MUST use the existing themed SnackBar surface, remain
  readable with large text, and be announced by assistive technology.
- **FR-012**: The feature MUST NOT add a runtime dependency, a database schema
  change, network access, or the Android `INTERNET` permission.
- **FR-013**: The app version MUST be bumped and a release APK MUST be rebuilt.

### Key Entities

- **Launcher icon set**: Android density PNGs, an adaptive-icon XML pair, and the
  iOS app-icon PNG set. No runtime state.
- **Exit guard state**: An in-memory armed/idle flag and a two-second timer. It is
  never persisted.

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: The 48dp Android icon is the custom reel mark and no default
  Flutter icon remains in the Android or iOS asset sets.
- **SC-002**: Android API 26+ resolves the adaptive icon, round launchers resolve
  the round resource, and all 15 iOS images match their declared dimensions.
- **SC-003**: In widget tests, a single Back press produces the hint and zero
  exit calls; a second press within two seconds produces exactly one exit call.
- **SC-004**: In widget tests, a Back press after the two-second window produces
  a second hint and zero exit calls.
- **SC-005**: In widget tests, a pushed route closes on one Back press without
  invoking the exit action.
- **SC-006**: `dart format`, `flutter analyze`, and the full `flutter test` suite
  pass, and the release APK still has no `INTERNET` permission.

## Assumptions

- The app has no visible "Exit" button today; the system Back button and back
  gesture are the exit affordance this feature guards.
- A two-second window matches the familiar Android double-back pattern and the
  lifetime of the themed SnackBar hint.
- The existing generated icon tool is the right place to keep the artwork
  reproducible; no image package is added.
