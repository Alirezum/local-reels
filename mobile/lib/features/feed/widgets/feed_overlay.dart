import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/media/media_item.dart';
import '../../../services/discovery/selection.dart';
import '../../../services/playback/playback_progress.dart';
import '../../../theme/app_theme.dart';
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
    final theme = Theme.of(context);
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: _Wordmark()),
                      _PillButton(
                        label: order.shortLabel,
                        icon: order == FeedOrder.weighted
                            ? Icons.auto_awesome
                            : Icons.shuffle,
                        onTap: onToggleOrder,
                        semanticLabel: 'Switch order. Current: ${order.label}',
                      ),
                      const SizedBox(width: 8),
                      _FilterButton(
                        active: filterActive,
                        count: activeFilterCount,
                        onTap: onFilters,
                      ),
                      const SizedBox(width: 8),
                      _CircleButton(
                        icon: Icons.settings_outlined,
                        semanticLabel: 'Settings',
                        onTap: onSettings,
                      ),
                    ],
                  ),
                  if (indexing || indexingError != null) ...[
                    const SizedBox(height: 10),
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
          right: 14,
          bottom: 26,
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CircleButton(
                  icon: Icons.playlist_play_rounded,
                  semanticLabel: 'Daily batch',
                  onTap: onBatch,
                ),
                const SizedBox(height: 12),
                _CircleButton(
                  icon: Icons.insights_outlined,
                  semanticLabel: 'Watch dashboard',
                  onTap: onDashboard,
                ),
                const SizedBox(height: 12),
                _CircleButton(
                  icon: muted
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  semanticLabel: muted ? 'Unmute videos' : 'Mute videos',
                  onTap: onToggleMute,
                ),
                const SizedBox(height: 12),
                _CircleButton(
                  icon: item.favorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  iconColor: item.favorite ? AppColors.pink : Colors.white,
                  semanticLabel: item.favorite
                      ? 'Remove from favorites'
                      : 'Add to favorites',
                  onTap: onToggleFavorite,
                ),
                const SizedBox(height: 12),
                _CircleButton(
                  icon: Icons.visibility_off_outlined,
                  semanticLabel: 'Hide this item',
                  onTap: onHide,
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 92,
          bottom: 28,
          child: SafeArea(
            top: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _subtitle(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 10),
                PlaybackScrubber(progress: progress),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _subtitle(MediaItem item) {
    final parts = <String>[item.mediaType.label];
    if (item.isVideo && item.durationMs > 0) {
      parts.add(_formatDuration(item.duration));
    }
    if (item.albumPath.isNotEmpty) {
      parts.add(item.albumPath);
    }
    return parts.join('  ·  ');
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }
}

class _Wordmark extends StatelessWidget {
  const _Wordmark();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: const BoxDecoration(
            gradient: accentGradient,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'LOCAL REELS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              letterSpacing: 2.2,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.chrome.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.chromeStrong),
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
                color: AppColors.pink,
              ),
            )
          else
            Icon(
              error != null ? Icons.error_outline : Icons.check_circle_outline,
              size: 14,
              color: error != null ? AppColors.danger : AppColors.textSecondary,
            ),
          const SizedBox(width: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: error != null ? AppColors.danger : AppColors.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: const Color(0x66000000),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: AppColors.textSecondary),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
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
        _CircleButton(
          icon: active ? Icons.filter_alt : Icons.filter_alt_outlined,
          semanticLabel: label,
          iconColor: active ? AppColors.gold : Colors.white,
          onTap: onTap,
        ),
        if (active)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              decoration: BoxDecoration(
                gradient: accentGradient,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.black54),
              ),
              alignment: Alignment.center,
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CircleButton extends StatelessWidget {
  const _CircleButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: semanticLabel,
        child: Material(
          color: const Color(0x66000000),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(icon, size: 23, color: iconColor),
            ),
          ),
        ),
      ),
    );
  }
}
