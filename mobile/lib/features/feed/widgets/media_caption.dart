import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/media/media_item.dart';
import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';

/// Compact filename and album block for the playback captions.
///
/// The block is hidden while a video is actively playing so the media stays
/// unobstructed. Pausing reveals it again. Photos and videos without transport
/// show it because there is no playing state to hide.
class MediaTitle extends StatelessWidget {
  const MediaTitle({
    super.key,
    required this.item,
    required this.progress,
    this.titleSize = 20,
    this.showAlbum = true,
  });

  final MediaItem item;
  final ValueListenable<PlaybackProgress?> progress;
  final double titleSize;
  final bool showAlbum;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlaybackProgress?>(
      valueListenable: progress,
      builder: (context, value, _) {
        if (value?.playing ?? false) {
          return const SizedBox.shrink();
        }
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                item.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
              if (showAlbum && item.albumPath.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  'Album: ${item.albumPath}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
