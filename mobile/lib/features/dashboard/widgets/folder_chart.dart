import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../services/stats/dashboard_stats.dart';
import '../../../theme/app_theme.dart';

class FolderChart extends StatelessWidget {
  const FolderChart({super.key, required this.folders});

  final List<FolderActivity> folders;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (folders.isEmpty) {
      return const Text(
        'No folder activity in this range.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }
    final totalMs = folders.fold<int>(0, (sum, row) => sum + row.watchedMs);
    return Semantics(
      label:
          'Folder breakdown. ${folders.length} folders, ${formatWatchDuration(totalMs)} watched.',
      child: Column(
        children: [
          for (var i = 0; i < folders.length; i++)
            Padding(
              padding: EdgeInsets.only(
                bottom: i == folders.length - 1 ? 0 : 18,
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          folders[i].folder == '(root)'
                              ? 'Root folder'
                              : folders[i].folder,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${totalMs <= 0 ? 0 : (folders[i].watchedMs * 100 / totalMs).round()}%',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: SizedBox(
                      height: 2,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          const ColoredBox(color: AppColors.hairline),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: totalMs <= 0
                                ? 0
                                : (folders[i].watchedMs / totalMs).clamp(
                                    0.0,
                                    1.0,
                                  ),
                            child: ColoredBox(
                              color: i == 0
                                  ? AppColors.gold
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
