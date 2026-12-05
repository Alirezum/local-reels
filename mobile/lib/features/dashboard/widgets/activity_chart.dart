import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../services/stats/dashboard_stats.dart';
import '../dashboard_controller.dart';
import '../../../theme/app_theme.dart';

class ActivityChart extends StatelessWidget {
  const ActivityChart({super.key, required this.data, required this.grouping});

  final List<DailyActivity> data;
  final DashboardGrouping grouping;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (data.isEmpty) {
      return const Text(
        'No activity in this range.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }
    final totalMs = data.fold<int>(0, (sum, row) => sum + row.watchedMs);
    final totalViews = data.fold<int>(0, (sum, row) => sum + row.views);
    final maxMs = data.fold<int>(0, (max, row) {
      return row.watchedMs > max ? row.watchedMs : max;
    });
    final start = data.first.day;
    final end = data.last.day;

    return Semantics(
      label:
          '${grouping.label} activity. ${formatWatchDuration(totalMs)} watched across $totalViews views.',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.chrome,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.chromeStrong),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    formatWatchDuration(totalMs),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  '$totalViews ${totalViews == 1 ? 'view' : 'views'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 136,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final row in data)
                    Expanded(
                      child: Tooltip(
                        message: grouping == DashboardGrouping.weekly
                            ? 'Week of ${_shortDate(row.day)}: ${formatWatchDuration(row.watchedMs)}, ${row.views} views'
                            : '${_shortDate(row.day)}: ${formatWatchDuration(row.watchedMs)}, ${row.views} views',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 1),
                          child: Container(
                            height: maxMs == 0
                                ? 2
                                : 2 + (126 * row.watchedMs / maxMs),
                            decoration: BoxDecoration(
                              gradient: row.watchedMs == 0
                                  ? null
                                  : accentGradient,
                              color: row.watchedMs == 0
                                  ? AppColors.chromeStrong
                                  : null,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  _shortDate(start),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  _shortDate(end),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _shortDate(DateTime day) => '${_months[day.month - 1]} ${day.day}';
