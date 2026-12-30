import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/media_item.dart';
import 'package:local_reels/data/media/photo_manager_source.dart';
import 'package:local_reels/features/feed/widgets/reel_page.dart';
import 'package:local_reels/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

MediaItem _item(String id, {MediaType type = MediaType.video}) {
  return MediaItem(
    assetId: id,
    sourceId: 'all',
    displayName: type == MediaType.video ? '$id.mp4' : '$id.jpg',
    albumPath: 'DCIM/Camera',
    mediaType: type,
    durationMs: type == MediaType.video ? 10000 : 0,
    width: 1080,
    height: 1920,
    modifiedAt: 1,
    firstSeenAt: 1,
    lastSeenAt: 1,
  );
}

class _FakePhotoSource extends PhotoManagerSource {
  _FakePhotoSource({this.delayedFiles = const {}, this.file});

  final Map<String, Completer<File?>> delayedFiles;
  final File? file;

  @override
  Future<File?> fileFor(String assetId) {
    final delayed = delayedFiles[assetId];
    if (delayed != null) {
      return delayed.future;
    }
    return Future<File?>.value(file);
  }

  @override
  Future<Uint8List?> thumbnailFor(
    String assetId, {
    required int width,
    required int height,
  }) async {
    return null;
  }
}

class _FakeVideoPlatform extends VideoPlayerPlatform {
  final StreamController<VideoEvent> _events =
      StreamController<VideoEvent>.broadcast();
  int _nextId = 1;
  int playCalls = 0;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    return _nextId++;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) {
    final events = _events;
    Future<void>.microtask(() {
      if (!events.isClosed) {
        events.add(
          VideoEvent(
            eventType: VideoEventType.initialized,
            duration: const Duration(seconds: 10),
            size: const Size(1080, 1920),
          ),
        );
      }
    });
    return events.stream;
  }

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> play(int playerId) async {
    playCalls++;
  }

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> dispose(int playerId) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Widget buildViewWithOptions(VideoViewOptions options) {
    return const SizedBox.expand(key: Key('fake-video'));
  }

  Future<void> close() => _events.close();
}

void main() {
  testWidgets('defers an offscreen failure until the page becomes active', (
    tester,
  ) async {
    final errors = <MediaItem>[];
    final playing = <String>[];
    final item = _item('a');

    Widget build({required bool active, required bool appActive}) {
      return MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: item,
            active: active,
            appActive: appActive,
            muted: true,
            photoSource: _FakePhotoSource(),
            onPlayingChanged: (value, id) => playing.add('$value:$id'),
            onError: errors.add,
          ),
        ),
      );
    }

    await tester.pumpWidget(build(active: false, appActive: true));
    await tester.pump();
    await tester.pump();

    expect(errors, isEmpty);
    expect(playing, isEmpty);

    await tester.pumpWidget(build(active: true, appActive: true));
    await tester.pump();

    expect(errors, [item]);
    expect(playing, ['false:a']);

    await tester.pumpWidget(build(active: true, appActive: true));
    await tester.pump();
    expect(errors, hasLength(1));
  });

  testWidgets('waits for foreground before reporting an active failure', (
    tester,
  ) async {
    final errors = <MediaItem>[];
    final item = _item('a');

    Widget build({required bool appActive}) {
      return MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: item,
            active: true,
            appActive: appActive,
            muted: true,
            photoSource: _FakePhotoSource(),
            onPlayingChanged: (_, _) {},
            onError: errors.add,
          ),
        ),
      );
    }

    await tester.pumpWidget(build(appActive: false));
    await tester.pump();
    await tester.pump();
    expect(errors, isEmpty);

    await tester.pumpWidget(build(appActive: true));
    await tester.pump();
    expect(errors, [item]);
  });

  testWidgets('stale initialization cannot fail the replacement item', (
    tester,
  ) async {
    final completer = Completer<File?>();
    final errors = <MediaItem>[];
    final first = _item('a');
    final second = _item('b', type: MediaType.image);
    final source = _FakePhotoSource(delayedFiles: {'a': completer});

    Widget build(MediaItem item) {
      return MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: item,
            active: true,
            appActive: true,
            muted: true,
            photoSource: source,
            onPlayingChanged: (_, _) {},
            onError: errors.add,
          ),
        ),
      );
    }

    await tester.pumpWidget(build(first));
    await tester.pump();

    await tester.pumpWidget(build(second));
    await tester.pump();
    completer.complete(null);
    await tester.pump();
    await tester.pump();

    expect(errors, isEmpty);
    expect(find.bySemanticsLabel('Photo b.jpg'), findsOneWidget);
  });

  testWidgets('disposing while initializing does not throw or report', (
    tester,
  ) async {
    final completer = Completer<File?>();
    final errors = <MediaItem>[];
    final source = _FakePhotoSource(delayedFiles: {'a': completer});

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: _item('a'),
            active: true,
            appActive: true,
            muted: true,
            photoSource: source,
            onPlayingChanged: (_, _) {},
            onError: errors.add,
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.pumpWidget(const SizedBox.shrink());
    completer.complete(null);
    await tester.pump();

    expect(errors, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('photos are labelled and inert in semantics', (tester) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: _item('a', type: MediaType.image),
            active: true,
            appActive: true,
            muted: true,
            photoSource: _FakePhotoSource(),
            onPlayingChanged: (_, _) {},
            onError: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();

    final finder = find.bySemanticsLabel('Photo a.jpg');
    expect(finder, findsOneWidget);
    final data = tester.getSemantics(finder).getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('videos expose playing and paused semantics with tap action', (
    tester,
  ) async {
    final previousPlatform = VideoPlayerPlatform.instance;
    final platform = _FakeVideoPlatform();
    VideoPlayerPlatform.instance = platform;
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Scaffold(
            body: ReelPage(
              item: _item('a'),
              active: true,
              appActive: true,
              muted: true,
              photoSource: _FakePhotoSource(file: File('/tmp/reel-test.mp4')),
              onPlayingChanged: (_, _) {},
              onError: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      var finder = find.bySemanticsLabel('Video a.mp4, playing');
      expect(finder, findsOneWidget);
      var data = tester.getSemantics(finder).getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hint, 'Double tap to pause');

      await tester.tap(finder);
      await tester.pump();
      await tester.pump();

      finder = find.bySemanticsLabel('Video a.mp4, paused');
      expect(finder, findsOneWidget);
      data = tester.getSemantics(finder).getSemanticsData();
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hint, 'Double tap to play');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    } finally {
      handle.dispose();
      VideoPlayerPlatform.instance = previousPlatform;
      await platform.close();
    }
  });

  testWidgets('failed videos expose an unavailable state in semantics', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: ReelPage(
            item: _item('a'),
            active: true,
            appActive: true,
            muted: true,
            photoSource: _FakePhotoSource(),
            onPlayingChanged: (_, _) {},
            onError: (_) {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(
      find.bySemanticsLabel('Video a.mp4, unavailable offline'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
