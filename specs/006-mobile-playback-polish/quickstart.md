# Quickstart: Mobile Playback Polish and Redesign

**Feature**: `006-mobile-playback-polish`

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
flutter test test/features/round_advance_page_test.dart
flutter test test/features/batch_controller_test.dart
flutter test test/features/feed_screen_test.dart
```

## Manual phone checklist

### Feed rounds

1. Seed at least three eligible items (or use a small folder source).
2. Open the feed and swipe through the round.
3. Swipe up once more on the last slide.
4. Confirm “Starting the next round…” appears, then the first item of a new round.
5. Confirm the previous last item is not first (unless only one item exists).
6. Confirm the header/filters/actions still work and the app did not lose the current
   source.

### Daily batch passes

1. Create a batch of four and note the items.
2. Swipe through all four and swipe up once more.
3. Confirm “Starting another pass…” appears, then `1/4` on a shuffled pass.
4. Confirm the previous last item is not first.
5. Reopen the batch; confirm the set is the same and the order may differ.
6. Remove one item mid-pass; confirm the denominator shrinks and the next pass excludes
   it.
7. Create a one-item batch; swipe up and confirm the same item loops.

### Playback chrome

1. Open a video longer than 30 seconds.
2. Confirm a thin bar and `current / total` time appear under the caption.
3. Confirm the bar advances while playing and freezes while paused.
4. Swipe away and back; confirm the bar resets.
5. Open a photo; confirm neither bar nor time appears.
6. Enable TalkBack/VoiceOver; confirm the bar announces current and total time.

### Redesign and accessibility

1. Walk feed, filters, batch setup/choice/feed/empty, settings, hidden items, dashboard.
2. Confirm all actions are reachable at 360×640 and 420×900.
3. Check large text and reduced motion.
4. Confirm controls meet 44×44 logical pixels and contrast is readable.

## Build the APK

```bash
cd mobile
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk ../dist/local-reels-0.4.0.apk
sha256sum ../dist/local-reels-0.4.0.apk
```

Verify offline:

```bash
$ANDROID_HOME/build-tools/36.0.0/aapt2 dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

The output must not contain `android.permission.INTERNET`.
