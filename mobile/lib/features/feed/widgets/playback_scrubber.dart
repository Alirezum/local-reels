import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';

/// Thin transport rail plus current/total time for the active video.
///
/// Renders nothing while the active item has no meaningful progress, so photos
/// and unknown durations never show a dead control. When [onSeek] is provided,
/// the rail accepts a tap or horizontal drag and reports the requested target
/// position while keeping a 44dp touch surface around the thin visible rail.
class PlaybackScrubber extends StatelessWidget {
  const PlaybackScrubber({super.key, required this.progress, this.onSeek});

  final ValueListenable<PlaybackProgress?> progress;
  final ValueChanged<Duration>? onSeek;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackProgress?>(
      valueListenable: progress,
      builder: (context, value, _) {
        if (value == null) {
          return const SizedBox.shrink();
        }
        final current = value.clampedPosition;
        final label =
            'Playback progress, ${formatPlaybackTime(current)} of '
            '${formatPlaybackTime(value.duration)}';
        final seekable = onSeek != null;
        return Semantics(
          container: true,
          label: label,
          onIncrease: seekable
              ? () => _seekBy(value, const Duration(seconds: 10))
              : null,
          onDecrease: seekable
              ? () => _seekBy(value, const Duration(seconds: -10))
              : null,
          child: ExcludeSemantics(
            child: Column(
              key: const Key('playback-scrubber'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      value.currentLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        letterSpacing: 0.2,
                        color: AppColors.textPrimary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      ' / ${value.totalLabel}',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.2,
                        letterSpacing: 0.2,
                        color: AppColors.textSecondary,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    void seekAt(Offset localPosition) {
                      _seekToFraction(value, localPosition.dx / width);
                    }

                    return GestureDetector(
                      key: const Key('playback-seek-surface'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: seekable
                          ? (details) => seekAt(details.localPosition)
                          : null,
                      onHorizontalDragStart: seekable
                          ? (details) => seekAt(details.localPosition)
                          : null,
                      onHorizontalDragUpdate: seekable
                          ? (details) => seekAt(details.localPosition)
                          : null,
                      child: SizedBox(
                        height: 44,
                        child: Center(
                          child: HairlineProgress(value: value.fraction),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _seekBy(PlaybackProgress value, Duration delta) {
    _seekTo(value, value.clampedPosition + delta);
  }

  void _seekToFraction(PlaybackProgress value, double fraction) {
    final total = value.duration.inMicroseconds;
    if (total <= 0) {
      return;
    }
    final target = (total * fraction.clamp(0.0, 1.0)).round();
    _seekTo(value, Duration(microseconds: target));
  }

  void _seekTo(PlaybackProgress value, Duration target) {
    final total = value.duration;
    if (total <= Duration.zero) {
      return;
    }
    final clamped = target.inMilliseconds.clamp(0, total.inMilliseconds);
    onSeek?.call(Duration(milliseconds: clamped));
  }
}
