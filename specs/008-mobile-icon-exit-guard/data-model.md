# Data Model: Mobile Launcher Icon and Exit Guard

**Feature**: `008-mobile-icon-exit-guard`

This feature adds no database tables, columns, or migrations. It adds one
ephemeral UI state machine and one static asset set.

## Exit Guard State

| Field | Type | Lifetime | Description |
| --- | --- | --- | --- |
| `armed` | `bool` | In memory, per root route | `false` on first load; set to `true` after the first Back press; reset to `false` when the window expires or the exit action runs. |
| `resetTimer` | `Timer?` | In memory | Fires after the two-second window and clears `armed`. Cancelled on dispose and before a new window starts. |
| `window` | `Duration` | Widget configuration | Defaults to two seconds. |
| `message` | `String` | Widget configuration | Defaults to "Press back again to exit". |
| `onExit` | `VoidCallback?` | Widget configuration | Test/integration hook; when null the guard calls `SystemNavigator.pop()`. |

### State transitions

```text
idle --Back--> armed (show hint)
armed --Back within window--> exit (call onExit/SystemNavigator.pop)
armed --window expires--> idle (hint hides)
idle --Back from a pushed route--> pushed route pops; guard untouched
```

The guard is never persisted and never reads media or settings.

## Launcher Icon Assets

### Android

| Resource | Size | Purpose |
| --- | --- | --- |
| `mipmap-mdpi/ic_launcher.png` | 48×48 | Legacy icon |
| `mipmap-hdpi/ic_launcher.png` | 72×72 | Legacy icon |
| `mipmap-xhdpi/ic_launcher.png` | 96×96 | Legacy icon |
| `mipmap-xxhdpi/ic_launcher.png` | 144×144 | Legacy icon |
| `mipmap-xxxhdpi/ic_launcher.png` | 192×192 | Legacy icon |
| `mipmap-*/ic_launcher_round.png` | same as density | Round launcher |
| `mipmap-*/ic_launcher_foreground.png` | same as density | Adaptive foreground |
| `mipmap-anydpi-v26/ic_launcher.xml` | vector XML | Adaptive composition |
| `mipmap-anydpi-v26/ic_launcher_round.xml` | vector XML | Round adaptive composition |
| `values/colors.xml` | — | `ic_launcher_background` = `#0C0B0A` |

### iOS

The existing `AppIcon.appiconset` filenames and point sizes are unchanged; the
generator overwrites all 15 PNGs:

`20@1x`, `20@2x`, `20@3x`, `29@1x`, `29@2x`, `29@3x`, `40@1x`, `40@2x`,
`40@3x`, `60@2x`, `60@3x`, `76@1x`, `76@2x`, `83.5@2x`, `1024@1x`.

## Icon Mark Geometry

- Canvas: normalized 0..1, supersampled 4× per axis.
- Ground: warm near-black `#0C0B0A` with an amber radial glow and vignette.
- Reel disc: radius `0.355` of the canvas, amber vertical gradient.
- Reel windows: six circles, orbit radius `0.215`, window radius `0.052`,
  transparent so the ground shows through.
- Play triangle: linen `#F0EBE3`, x `0.442..0.612`, y `0.398..0.602`, with a
  soft dark offset shadow.
- Adaptive foreground: the same mark scaled to `0.90` so it stays inside the
  Android safe zone.

No text, gradients requiring shaders, or external images are used.
