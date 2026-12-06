# Research: Mobile Launcher Icon and Exit Guard

**Feature**: `008-mobile-icon-exit-guard`

## 1. Launcher icon generation

**Decision**: Keep the existing dependency-free Dart generator and draw a new
mark with a supersampled rasterizer.

**Rationale**: The app is offline and already avoids asset tooling packages. A
small `dart run tool/generate_app_icons.dart` command regenerates every Android
density and every iOS size deterministically. The generator writes RGBA PNGs
directly, so no image package or network fetch is needed.

**Mark**: A warm amber disc with six reel windows and a linen play triangle on a
near-black ground with a subtle amber glow. The six windows and the triangle
stay readable at 48dp; text would not.

**Alternatives considered**:

- `flutter_launcher_icons` plus a source PNG: adds a dev dependency and a
  pub-cache download for a one-off asset.
- A single 1024px source scaled by the launcher: Android density assets and iOS
  point sizes still need generating, and offline scaling would require a tool.
- A monogram-only mark: less specific than the reel, which matches the product
  name and the existing cinema palette.

## 2. Android adaptive icons

**Decision**: Add `mipmap-anydpi-v26/ic_launcher.xml` and
`ic_launcher_round.xml` with a `@color/ic_launcher_background` background and
the generated `@mipmap/ic_launcher_foreground` layer. Add `android:roundIcon` to
the manifest.

**Rationale**: Android 8+ masks adaptive icons; a legacy square PNG would be
cropped or letterboxed by some launchers. The foreground is rendered at 90% of
the canvas so the disc stays inside the 66.7% adaptive safe zone.

**Alternatives considered**:

- Legacy PNG only: simpler, but inconsistent on modern launchers.
- Full-bleed background PNG: adds five more assets for a glow that is already
  present in the legacy icon; a flat near-black background is the standard
  adaptive treatment.

## 3. Back guard mechanism

**Decision**: Use `PopScope(canPop: false, onPopInvokedWithResult: ...)` on the
root route, with a two-second `Timer`, a themed SnackBar, and
`SystemNavigator.pop()`.

**Rationale**: `WillPopScope` is deprecated and does not cooperate with Android's
predictive back gesture. `PopScope` is the current API and lets the root route
veto the pop while pushed routes keep their normal behavior. The guard lives
inside `MaterialApp.home`, so it is below the app's `ScaffoldMessenger` and
covers every root state (splash, onboarding, permission gate, indexing, feed).

**Timing**: Two seconds matches the familiar Android double-back pattern and the
SnackBar lifetime. The timer is reset on a successful second press and on
dispose. The hint is replaced rather than stacked if Back is pressed again after
the window.

**Alternatives considered**:

- A visible "Exit" button with a double-tap detector: the app has no exit button
  today, and adding one would create a new affordance and more UI.
- A confirmation dialog: heavier than the standard transient hint and requires a
  second target tap.
- A long-press exit: not discoverable and conflicts with the feed's gestures.

## 4. Test strategy

**Decision**: Inject the exit action into `ExitGuard` for tests; send Back with
`tester.binding.handlePopRoute()`; use fake time with `tester.pump(Duration)`.
Add a static asset test that parses PNG IHDR dimensions and checks the manifest
and adaptive XML references.

**Rationale**: The exit action must not actually close the test process. The
root route can be exercised directly without bootstrapping SQLite or media. The
asset test catches a missing density, a wrong iOS size, or a manifest regression
without decoding every pixel.

## 5. Compatibility and constraints

- No `INTERNET` permission is added.
- No new runtime dependency.
- No database or media changes.
- The icon set is static; the exit guard is ephemeral.
- The guard is Android-focused; on iOS the root route has no system Back, so the
  widget is inert unless a back action is invoked.
