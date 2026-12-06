import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../../data/media/media_item.dart';
import '../../../data/media/photo_manager_source.dart';
import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';

class ReelPage extends StatefulWidget {
  const ReelPage({
    super.key,
    required this.item,
    required this.active,
    required this.appActive,
    required this.muted,
    required this.photoSource,
    required this.onPlayingChanged,
    required this.onError,
    this.progress,
    this.seekRequests,
  });

  final MediaItem item;
  final bool active;
  final bool appActive;
  final bool muted;
  final PhotoManagerSource photoSource;
  final void Function(bool playing, String assetId) onPlayingChanged;
  final void Function(MediaItem item) onError;

  /// Shared transport sink owned by the screen. Only the active page writes to
  /// it; [null] means there is nothing meaningful to display.
  final ValueNotifier<PlaybackProgress?>? progress;

  /// Optional seek command channel owned by the screen. The active page
  /// consumes a non-null target and clears the notifier afterwards.
  final ValueNotifier<Duration?>? seekRequests;

  @override
  State<ReelPage> createState() => _ReelPageState();
}

class _ReelPageState extends State<ReelPage> {
  VideoPlayerController? _video;
  Future<Uint8List?>? _thumbFuture;
  bool _loadingVideo = false;
  bool _failed = false;
  bool _errorReported = false;
  bool _userPaused = false;
  bool _reduceMotion = false;
  bool _lastIsPlaying = false;
  bool _seeking = false;
  Duration? _pendingSeek;

  @override
  void initState() {
    super.initState();
    widget.seekRequests?.addListener(_onSeekRequested);
    _thumbFuture = _loadThumb();
    if (widget.item.isVideo) {
      _initVideo();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion != _reduceMotion) {
      _reduceMotion = reduceMotion;
      if (_reduceMotion && (_video?.value.isPlaying ?? false)) {
        _video?.pause();
        _report(false);
      }
    }
  }

  @override
  void didUpdateWidget(covariant ReelPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.seekRequests != widget.seekRequests) {
      oldWidget.seekRequests?.removeListener(_onSeekRequested);
      widget.seekRequests?.addListener(_onSeekRequested);
    }
    if (oldWidget.item.assetId != widget.item.assetId) {
      if (widget.active) {
        widget.progress?.value = null;
      }
      _disposeVideo();
      _failed = false;
      _errorReported = false;
      _userPaused = false;
      _thumbFuture = _loadThumb();
      if (widget.item.isVideo) {
        _initVideo();
      }
      return;
    }
    if (oldWidget.muted != widget.muted) {
      _video?.setVolume(widget.muted ? 0 : 1);
    }
    if (oldWidget.active != widget.active ||
        oldWidget.appActive != widget.appActive) {
      _handleVisibilityChange();
    }
  }

  Future<Uint8List?> _loadThumb() {
    return widget.photoSource.thumbnailFor(
      widget.item.assetId,
      width: widget.item.isVideo ? 720 : 1440,
      height: widget.item.isVideo ? 1280 : 2560,
    );
  }

  Future<void> _initVideo() async {
    if (mounted) {
      setState(() => _loadingVideo = true);
    }
    final file = await widget.photoSource.fileFor(widget.item.assetId);
    if (!mounted) {
      return;
    }
    if (file == null) {
      _fail();
      return;
    }
    final controller = VideoPlayerController.file(File(file.path));
    try {
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.setLooping(true);
      await controller.setVolume(widget.muted ? 0 : 1);
      controller.addListener(_onVideoChanged);
      setState(() {
        _video = controller;
        _loadingVideo = false;
      });
      _publishProgress();
      if (widget.active && widget.appActive && !_userPaused && !_reduceMotion) {
        await controller.play();
        _report(true);
        _publishProgress();
      }
    } catch (_) {
      await controller.dispose();
      _fail();
    }
  }

  void _onVideoChanged() {
    final video = _video;
    if (video == null) {
      return;
    }
    if (video.value.hasError) {
      _fail();
      return;
    }
    _publishProgress();
    if (video.value.isPlaying != _lastIsPlaying) {
      _lastIsPlaying = video.value.isPlaying;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _publishProgress() {
    final notifier = widget.progress;
    if (notifier == null || !widget.active) {
      return;
    }
    final video = _video;
    if (video == null ||
        !video.value.isInitialized ||
        video.value.hasError ||
        video.value.duration <= Duration.zero) {
      if (notifier.value != null) {
        notifier.value = null;
      }
      return;
    }
    final next = PlaybackProgress(
      position: video.value.position,
      duration: video.value.duration,
      playing: video.value.isPlaying,
    );
    if (notifier.value != next) {
      notifier.value = next;
    }
  }

  Future<void> _handleVisibilityChange() async {
    final video = _video;
    if (video == null || !video.value.isInitialized) {
      return;
    }
    if (!widget.active) {
      _userPaused = false;
      if (video.value.isPlaying) {
        await video.pause();
      }
      await video.seekTo(Duration.zero);
      _report(false);
      _publishProgress();
      return;
    }
    if (!widget.appActive) {
      if (video.value.isPlaying) {
        await video.pause();
      }
      _report(false);
      _publishProgress();
      return;
    }
    if (!_userPaused && !_reduceMotion) {
      await video.play();
      _report(true);
      _publishProgress();
    } else {
      _publishProgress();
    }
  }

  Future<void> _togglePlayback() async {
    final video = _video;
    if (video == null || !video.value.isInitialized) {
      return;
    }
    if (video.value.isPlaying) {
      await video.pause();
      _userPaused = true;
      _report(false);
    } else {
      await video.play();
      _userPaused = false;
      _report(true);
    }
    if (mounted) {
      setState(() {});
    }
    _publishProgress();
  }

  void _onSeekRequested() {
    final notifier = widget.seekRequests;
    final target = notifier?.value;
    if (notifier == null || target == null || !widget.active) {
      return;
    }
    notifier.value = null;
    final video = _video;
    if (video == null || !video.value.isInitialized || video.value.hasError) {
      return;
    }
    final duration = video.value.duration;
    if (duration <= Duration.zero) {
      return;
    }
    final clamped = Duration(
      milliseconds: target.inMilliseconds.clamp(0, duration.inMilliseconds),
    );
    _pendingSeek = clamped;
    if (!_seeking) {
      unawaited(_drainSeeks());
    }
  }

  Future<void> _drainSeeks() async {
    _seeking = true;
    try {
      while (_pendingSeek != null && mounted) {
        final target = _pendingSeek!;
        _pendingSeek = null;
        final video = _video;
        if (video == null ||
            !video.value.isInitialized ||
            video.value.hasError) {
          continue;
        }
        final wasPlaying = video.value.isPlaying;
        try {
          await video.seekTo(target);
        } catch (_) {
          return;
        }
        if (!mounted || video != _video) {
          return;
        }
        if (!wasPlaying && video.value.isPlaying) {
          await video.pause();
        }
      }
    } finally {
      _seeking = false;
      if (!mounted) {
        _pendingSeek = null;
      }
    }
    if (mounted) {
      _publishProgress();
    }
  }

  void _report(bool playing) {
    if (_errorReported) {
      return;
    }
    widget.onPlayingChanged(playing, widget.item.assetId);
  }

  void _fail() {
    if (_errorReported) {
      return;
    }
    _errorReported = true;
    if (widget.active) {
      widget.progress?.value = null;
    }
    if (mounted) {
      setState(() => _failed = true);
    }
    widget.onError(widget.item);
  }

  void _disposeVideo() {
    final video = _video;
    _video = null;
    _lastIsPlaying = false;
    if (video != null) {
      video.removeListener(_onVideoChanged);
      video.dispose();
    }
  }

  @override
  void dispose() {
    widget.seekRequests?.removeListener(_onSeekRequested);
    _disposeVideo();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Semantics(
      label: item.isVideo
          ? 'Video ${item.displayName}'
          : 'Photo ${item.displayName}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: item.isVideo ? _togglePlayback : null,
        child: ColoredBox(
          color: AppColors.canvas,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(child: _buildMedia()),
              if (_loadingVideo)
                const Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              if (_failed) _buildFailure(),
              if (!_failed &&
                  item.isVideo &&
                  _video != null &&
                  _video!.value.isInitialized &&
                  !_video!.value.isPlaying)
                IgnorePointer(child: _buildPausedBadge()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMedia() {
    final video = _video;
    if (video != null && video.value.isInitialized) {
      final size = video.value.size;
      if (size.width > 0 && size.height > 0) {
        return FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(video),
          ),
        );
      }
      return AspectRatio(
        aspectRatio: video.value.aspectRatio,
        child: VideoPlayer(video),
      );
    }
    return FutureBuilder<Uint8List?>(
      future: _thumbFuture,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return const Icon(
            Icons.image_outlined,
            size: 44,
            color: AppColors.textSecondary,
          );
        }
        return Image.memory(
          bytes,
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        );
      },
    );
  }

  Widget _buildFailure() {
    return ColoredBox(
      color: AppColors.canvas,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.broken_image_outlined,
              size: 40,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            Text(
              'This item cannot be played offline',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPausedBadge() {
    return Center(
      child: Container(
        width: 68,
        height: 68,
        decoration: const BoxDecoration(
          color: Color(0x66000000),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.play_arrow_rounded,
          size: 40,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
