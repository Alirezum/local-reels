# UI Contract: Launcher Icon and Exit Guard

**Feature**: `008-mobile-icon-exit-guard`

## 1. Launcher icon contract

- **Android manifest**: `<application>` MUST declare
  `android:icon="@mipmap/ic_launcher"` and
  `android:roundIcon="@mipmap/ic_launcher_round"`.
- **Android legacy**: `ic_launcher.png` and `ic_launcher_round.png` MUST exist at
  48, 72, 96, 144, and 192 pixels.
- **Android adaptive**: `mipmap-anydpi-v26/ic_launcher.xml` and
  `ic_launcher_round.xml` MUST compose
  `@color/ic_launcher_background` with `@mipmap/ic_launcher_foreground`.
- **Adaptive safe zone**: The foreground mark MUST be scaled to 0.90 of the
  canvas so the disc stays inside the central 66.7% safe zone.
- **iOS**: Every filename in `AppIcon.appiconset/Contents.json` MUST be present
  at its declared pixel size, including 1024×1024.
- **Visual**: Amber reel disc, six transparent windows, linen play triangle,
  warm near-black ground. No text. No default Flutter artwork.
- **Regeneration**: `cd mobile && dart run tool/generate_app_icons.dart` MUST
  reproduce the assets without network access or a new dependency.

## 2. Exit guard contract

### Public widget

```dart
ExitGuard({
  Key? key,
  required Widget child,
  VoidCallback? onExit,
  Duration window = const Duration(seconds: 2),
  String message = 'Press back again to exit',
})
```

### Behavior

| Event | State | Result |
| --- | --- | --- |
| First root Back | idle | `armed = true`; show themed SnackBar with `message`; no exit. |
| Second root Back within `window` | armed | Cancel timer; `armed = false`; call `onExit` or `SystemNavigator.pop()`. |
| `window` expires | armed | `armed = false`; SnackBar hides; no exit. |
| Back on a pushed route | any | Pushed route pops normally; guard callback is not invoked. |
| Back on a dialog/bottom sheet | any | Modal surface dismisses; guard callback is not invoked. |
| Widget disposed | any | Cancel timer; no callback. |

### Copy

- Hint: `Press back again to exit`
- No other user-facing copy is added.

### Accessibility

- The hint is a standard SnackBar, so assistive technology announces it.
- The hint wraps at large text sizes; it does not use a fixed height.
- The guard does not request focus, pause playback, or change the current item.
- Reduced motion does not change the guard; the SnackBar uses the theme's normal
  animation and is not required for the exit action.

### Placement

`ExitGuard` wraps `MaterialApp.home` inside `LocalReelsApp`, below the app's
`ScaffoldMessenger` and above every root state. It MUST NOT wrap `MaterialApp`
itself.

## 3. Regression guarantees

- No `INTERNET` permission.
- No new runtime dependency.
- No database schema or media write.
- Settings, Hidden items, the daily batch, the dashboard, dialogs, and bottom
  sheets keep their existing single-Back behavior.
- The feed's playback, seek, captions, and watch tracking are untouched.
