import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/features/feed/widgets/media_caption.dart';
import 'package:local_reels/services/playback/playback_progress.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

MediaItem _item() {
  return const MediaItem(
    assetId: 'a',
    sourceId: 'all',
    displayName: 'a-very-long-clip-name.mp4',
    albumPath: 'DCIM/Camera',
    mediaType: MediaType.video,
    durationMs: 60000,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
    firstSeenAt: 1,
    lastSeenAt: 1,
  );
}

void main() {
  Future<void> pump(
    WidgetTester tester,
    ValueNotifier<PlaybackProgress?> progress,
  ) {
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: MediaTitle(item: _item(), progress: progress),
        ),
      ),
    );
  }

  testWidgets('hides the filename and album while playing', (tester) async {
    final progress = ValueNotifier<PlaybackProgress?>(
      const PlaybackProgress(
        position: Duration(seconds: 3),
        duration: Duration(minutes: 1),
        playing: true,
      ),
    );
    addTearDown(progress.dispose);
    await pump(tester, progress);

    expect(find.text('a-very-long-clip-name.mp4'), findsNothing);
    expect(find.text('Album: DCIM/Camera'), findsNothing);
  });

  testWidgets('shows a compact two-line title when paused', (tester) async {
    final progress = ValueNotifier<PlaybackProgress?>(
      const PlaybackProgress(
        position: Duration(seconds: 3),
        duration: Duration(minutes: 1),
        playing: false,
      ),
    );
    addTearDown(progress.dispose);
    await pump(tester, progress);

    final title = tester.widget<Text>(find.text('a-very-long-clip-name.mp4'));
    expect(title.maxLines, 2);
    expect(title.style?.fontSize, 20);
    expect(find.text('Album: DCIM/Camera'), findsOneWidget);
  });

  testWidgets('shows the filename for a photo with no transport', (
    tester,
  ) async {
    final progress = ValueNotifier<PlaybackProgress?>(null);
    addTearDown(progress.dispose);
    await pump(tester, progress);

    expect(find.text('a-very-long-clip-name.mp4'), findsOneWidget);
    expect(find.text('Album: DCIM/Camera'), findsOneWidget);
  });

  testWidgets('updates visibility when playback pauses', (tester) async {
    final progress = ValueNotifier<PlaybackProgress?>(
      const PlaybackProgress(
        position: Duration(seconds: 3),
        duration: Duration(minutes: 1),
        playing: true,
      ),
    );
    addTearDown(progress.dispose);
    await pump(tester, progress);
    expect(find.text('a-very-long-clip-name.mp4'), findsNothing);

    progress.value = const PlaybackProgress(
      position: Duration(seconds: 3),
      duration: Duration(minutes: 1),
      playing: false,
    );
    await tester.pump();
    expect(find.text('a-very-long-clip-name.mp4'), findsOneWidget);
  });
}
