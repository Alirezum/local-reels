import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';

/// Thin transport bar plus current/total time for the active video.
///
/// Renders nothing while the active item has no meaningful progress, so photos
/// and unknown durations never show a dead control.
class PlaybackScrubber extends StatelessWidget {
  const PlaybackScrubber({super.key, required this.progress});

  final ValueListenable<PlaybackProgress?> progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 3,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const ColoredBox(color: Color(0x33FFFFFF)),
                        FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: value.fraction.clamp(0.0, 1.0),
                          child: const DecoratedBox(
                            decoration: BoxDecoration(gradient: accentGradient),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value.currentLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      ' / ${value.totalLabel}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
