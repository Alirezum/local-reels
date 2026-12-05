import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/media/media_item.dart';
import '../../../services/discovery/selection.dart';
import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';
import 'playback_scrubber.dart';

class FeedOverlay extends StatelessWidget {
  const FeedOverlay({
    super.key,
    required this.item,
    required this.muted,
    required this.order,
    required this.onToggleMute,
    required this.onToggleFavorite,
    required this.onHide,
    required this.onToggleOrder,
    required this.onSettings,
    required this.onFilters,
    required this.onBatch,
    required this.onDashboard,
    required this.progress,
    this.filterActive = false,
    this.activeFilterCount = 0,
    this.indexing = false,
    this.indexed = 0,
    this.total = 0,
    this.indexingError,
  });

  final MediaItem item;
  final bool muted;
  final FeedOrder order;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleFavorite;
  final VoidCallback onHide;
  final VoidCallback onToggleOrder;
  final VoidCallback onSettings;
  final VoidCallback onFilters;
  final VoidCallback onBatch;
  final VoidCallback onDashboard;
  final ValueListenable<PlaybackProgress?> progress;
  final bool filterActive;
  final int activeFilterCount;
  final bool indexing;
  final int indexed;
  final int total;
  final String? indexingError;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: LocalReelsWordmark()),
                      CircleIconButton(
                        icon: order == FeedOrder.weighted
                            ? Icons.auto_awesome_outlined
                            : Icons.shuffle_rounded,
                        semanticLabel: 'Switch order. Current: ${order.label}',
                        onTap: onToggleOrder,
                      ),
                      const SizedBox(width: 8),
                      _FilterButton(
                        active: filterActive,
                        count: activeFilterCount,
                        onTap: onFilters,
                      ),
                      const SizedBox(width: 8),
                      CircleIconButton(
                        icon: Icons.settings_outlined,
                        semanticLabel: 'Settings',
                        onTap: onSettings,
                      ),
                    ],
                  ),
                  if (indexing || indexingError != null) ...[
                    const SizedBox(height: 12),
                    _IndexChip(
                      indexing: indexing,
                      indexed: indexed,
                      total: total,
                      error: indexingError,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 26,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAction(
                  icon: Icons.movie_filter_outlined,
                  label: 'Batch',
                  semanticLabel: 'Daily batch',
                  onTap: onBatch,
                ),
                const SizedBox(height: 14),
                CircleAction(
                  icon: Icons.insights_outlined,
                  label: 'Watch',
                  semanticLabel: 'Watch dashboard',
                  onTap: onDashboard,
                ),
                const SizedBox(height: 14),
                CircleAction(
                  icon: muted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  label: 'Sound',
                  semanticLabel: muted ? 'Unmute videos' : 'Mute videos',
                  onTap: onToggleMute,
                  active: !muted,
                ),
                const SizedBox(height: 14),
                CircleAction(
                  icon: item.favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  label: 'Keep',
                  semanticLabel: item.favorite
                      ? 'Remove from favorites'
                      : 'Add to favorites',
                  onTap: onToggleFavorite,
                  active: item.favorite,
                ),
                const SizedBox(height: 14),
                CircleAction(
                  icon: Icons.visibility_off_outlined,
                  label: 'Cut',
                  semanticLabel: 'Hide this item',
                  onTap: onHide,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 88,
          bottom: 28,
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _metaLabel(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.9,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.displaySmall
                      ?.copyWith(fontSize: 30, height: 1.08),
                ),
                if (item.albumPath.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Album: ${item.albumPath}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                ],
                const SizedBox(height: 16),
                PlaybackScrubber(progress: progress),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _metaLabel(MediaItem item) {
    final parts = <String>[item.mediaType.label.toUpperCase()];
    if (item.isVideo && item.durationMs > 0) {
      parts.add(_formatDuration(item.duration));
    }
    return parts.join('  ·  ');
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _IndexChip extends StatelessWidget {
  const _IndexChip({
    required this.indexing,
    required this.indexed,
    required this.total,
    required this.error,
  });

  final bool indexing;
  final int indexed;
  final int total;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final label = error != null
        ? 'Indexing failed'
        : total > 0
        ? 'Indexing $indexed / $total'
        : 'Indexing…';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.chrome.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (indexing && error == null)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: AppColors.gold,
              ),
            )
          else
            Icon(
              error != null ? Icons.error_outline : Icons.check_circle_outline,
              size: 14,
              color: error != null ? AppColors.rose : AppColors.textSecondary,
            ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: error != null ? AppColors.rose : AppColors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({
    required this.active,
    required this.count,
    required this.onTap,
  });

  final bool active;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = active ? 'Filters active: $count' : 'Filters';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleIconButton(
          icon: active ? Icons.filter_alt : Icons.filter_alt_outlined,
          semanticLabel: label,
          onTap: onTap,
          active: active,
        ),
        if (active)
          Positioned(
            top: -3,
            right: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                color: AppColors.gold,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: AppColors.canvas, width: 2),
              ),
              alignment: Alignment.center,
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: AppColors.canvas,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
