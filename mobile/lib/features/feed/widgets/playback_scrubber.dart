import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';

/// Thin transport rail plus current/total time for the active video.
///
/// Renders nothing while the active item has no meaningful progress, so photos
/// and unknown durations never show a dead control.
class PlaybackScrubber extends StatelessWidget {
  const PlaybackScrubber({super.key, required this.progress});

  final ValueListenable<PlaybackProgress?> progress;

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
        return Semantics(
          container: true,
          label: label,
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
                const SizedBox(height: 8),
                HairlineProgress(value: value.fraction),
              ],
            ),
          ),
        );
      },
    );
  }
}
