import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/features/feed/widgets/playback_scrubber.dart';
import 'package:local_reels/services/playback/playback_progress.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('formatPlaybackTime', () {
    test('formats minutes and seconds under an hour', () {
      expect(formatPlaybackTime(Duration.zero), '0:00');
      expect(formatPlaybackTime(const Duration(seconds: 5)), '0:05');
      expect(formatPlaybackTime(const Duration(seconds: 65)), '1:05');
      expect(
        formatPlaybackTime(const Duration(minutes: 59, seconds: 9)),
        '59:09',
      );
    });

    test('formats hours', () {
      expect(
        formatPlaybackTime(const Duration(hours: 1, seconds: 1)),
        '1:00:01',
      );
      expect(
        formatPlaybackTime(const Duration(hours: 2, minutes: 3, seconds: 4)),
        '2:03:04',
      );
    });

    test('formats invalid values as a placeholder', () {
      expect(formatPlaybackTime(null), '--:--');
      expect(formatPlaybackTime(const Duration(seconds: -1)), '--:--');
    });
  });

  group('PlaybackProgress', () {
    test('computes the filled fraction', () {
      const progress = PlaybackProgress(
        position: Duration(seconds: 15),
        duration: Duration(minutes: 1),
        playing: true,
      );
      expect(progress.fraction, 0.25);
      expect(progress.currentLabel, '0:15');
      expect(progress.totalLabel, '1:00');
    });

    test('clamps position and fraction to the duration', () {
      const over = PlaybackProgress(
        position: Duration(seconds: 90),
        duration: Duration(seconds: 60),
        playing: false,
      );
      expect(over.fraction, 1);
      expect(over.clampedPosition, const Duration(seconds: 60));

      const under = PlaybackProgress(
        position: Duration(seconds: -3),
        duration: Duration(seconds: 60),
        playing: false,
      );
      expect(under.fraction, 0);
      expect(under.clampedPosition, Duration.zero);
    });

    test('treats an unknown duration as zero progress', () {
      const unknown = PlaybackProgress(
        position: Duration.zero,
        duration: Duration.zero,
        playing: false,
      );
      expect(unknown.fraction, 0);
      expect(unknown.clampedPosition, Duration.zero);
    });

    test('compares by value', () {
      const value = PlaybackProgress(
        position: Duration(seconds: 1),
        duration: Duration(seconds: 2),
        playing: true,
      );
      expect(
        value,
        const PlaybackProgress(
          position: Duration(seconds: 1),
          duration: Duration(seconds: 2),
          playing: true,
        ),
      );
    });
  });

  group('PlaybackScrubber', () {
    Future<void> pump(
      WidgetTester tester,
      ValueNotifier<PlaybackProgress?> p, {
      ValueChanged<Duration>? onSeek,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: PlaybackScrubber(progress: p, onSeek: onSeek),
          ),
        ),
      );
    }

    testWidgets('renders nothing without progress', (tester) async {
      final progress = ValueNotifier<PlaybackProgress?>(null);
      addTearDown(progress.dispose);
      await pump(tester, progress);

      expect(find.byKey(const Key('playback-scrubber')), findsNothing);
    });

    testWidgets('shows bar, time, and semantics for a video', (tester) async {
      final handle = tester.ensureSemantics();
      final progress = ValueNotifier<PlaybackProgress?>(
        const PlaybackProgress(
          position: Duration(seconds: 15),
          duration: Duration(minutes: 1),
          playing: true,
        ),
      );
      addTearDown(progress.dispose);
      await pump(tester, progress);

      expect(find.byKey(const Key('playback-scrubber')), findsOneWidget);
      expect(find.text('0:15'), findsOneWidget);
      expect(find.text(' / 1:00'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Playback progress, 0:15 of 1:00'),
        findsOneWidget,
      );

      progress.value = null;
      await tester.pump();
      expect(find.byKey(const Key('playback-scrubber')), findsNothing);
      handle.dispose();
    });

    testWidgets('tap seeks to the touched fraction', (tester) async {
      final seeks = <Duration>[];
      final progress = ValueNotifier<PlaybackProgress?>(
        const PlaybackProgress(
          position: Duration.zero,
          duration: Duration(minutes: 1),
          playing: true,
        ),
      );
      addTearDown(progress.dispose);
      await pump(tester, progress, onSeek: seeks.add);

      final surface = find.byKey(const Key('playback-seek-surface'));
      expect(surface, findsOneWidget);
      final rect = tester.getRect(surface);
      await tester.tapAt(Offset(rect.left + rect.width / 2, rect.center.dy));
      await tester.pump();

      expect(seeks, isNotEmpty);
      expect(seeks.last.inMilliseconds, closeTo(30000, 1000));
    });

    testWidgets('drag seeks to the released fraction', (tester) async {
      final seeks = <Duration>[];
      final progress = ValueNotifier<PlaybackProgress?>(
        const PlaybackProgress(
          position: Duration.zero,
          duration: Duration(minutes: 1),
          playing: true,
        ),
      );
      addTearDown(progress.dispose);
      await pump(tester, progress, onSeek: seeks.add);

      final rect = tester.getRect(
        find.byKey(const Key('playback-seek-surface')),
      );
      await tester.dragFrom(
        Offset(rect.left + rect.width * 0.25, rect.center.dy),
        Offset(rect.width * 0.5, 0),
      );
      await tester.pump();

      expect(seeks, isNotEmpty);
      expect(seeks.last.inMilliseconds, closeTo(45000, 1000));
    });

    testWidgets('seek works while paused and clamps at the end', (
      tester,
    ) async {
      final seeks = <Duration>[];
      final progress = ValueNotifier<PlaybackProgress?>(
        const PlaybackProgress(
          position: Duration(seconds: 12),
          duration: Duration(seconds: 60),
          playing: false,
        ),
      );
      addTearDown(progress.dispose);
      await pump(tester, progress, onSeek: seeks.add);

      final rect = tester.getRect(
        find.byKey(const Key('playback-seek-surface')),
      );
      await tester.tapAt(Offset(rect.right - 1, rect.center.dy));
      await tester.pump();

      expect(seeks.last.inMilliseconds, greaterThanOrEqualTo(59000));
      expect(seeks.last.inMilliseconds, lessThanOrEqualTo(60000));
    });

    testWidgets('keeps a 44dp touch surface around the rail', (tester) async {
      final progress = ValueNotifier<PlaybackProgress?>(
        const PlaybackProgress(
          position: Duration.zero,
          duration: Duration(minutes: 1),
          playing: true,
        ),
      );
      addTearDown(progress.dispose);
      await pump(tester, progress, onSeek: (_) {});

      final rect = tester.getRect(
        find.byKey(const Key('playback-seek-surface')),
      );
      expect(rect.height, greaterThanOrEqualTo(44));
    });
  });
}
