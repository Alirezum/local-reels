# Quickstart: Mobile Caption and Playback Controls

**Feature**: `007-mobile-caption-controls`

## Prerequisites

```bash
cd mobile
flutter pub get
```

## Automated verification

```bash
cd mobile
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

Focused suites:

```bash
flutter test test/features/playback_progress_test.dart
flutter test test/features/media_caption_test.dart
flutter test test/features/feed_screen_test.dart
flutter test test/features/hidden_screen_test.dart
```

## Manual phone checklist

### Paused-only caption

1. Open a video longer than 30 seconds in the feed.
2. While it plays, confirm only the small metadata line and rail are visible; the
   filename and album are hidden.
3. Tap the video to pause; confirm a compact filename and album appear above the rail.
4. Tap again to resume; confirm they hide again.
5. Open a photo; confirm its compact filename is visible.
6. Repeat in the daily batch.

### Seek

1. Tap the middle of the rail; confirm the video jumps to roughly half its duration.
2. Drag the rail to 25% and 75%; confirm the video follows and the time label updates.
3. Pause, seek, and confirm the video stays paused.
4. Seek to both ends; confirm no error and normal looping.
5. Enable TalkBack/VoiceOver; confirm the rail announces current/total time and exposes
   a seek action.

### Hidden preview

1. Hide a photo and a video from the feed.
2. Open Settings → Hidden items.
3. Tap the photo; confirm a full-screen preview opens and Back returns.
4. Tap the video; confirm it plays, tap to pause, seek, and Back returns.
5. Confirm Restore still works after returning.

### Navigation cleanup

1. Open the feed; confirm there is no filter button, Batch action, or Watch action.
2. Open Settings; confirm Feed filters, Daily batch, and Watch dashboard still work.
3. Apply a filter in Settings; return to the feed and confirm it is still applied.
4. Trigger the filtered-empty state; confirm the clear-filters action still appears.

### Accessibility and layout

1. Check 360×640 and 420×900.
2. Set system text to the largest comfortable size; confirm the caption wraps to at most
   two lines and all controls remain reachable.
3. Enable reduced motion; confirm seeking and page changes do not add animation.

## Build the APK

```bash
cd mobile
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.6.0.apk
sha256sum ../dist/local-reels-0.6.0.apk
```

Verify offline:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

The output must not contain `android.permission.INTERNET`.
