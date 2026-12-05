import 'package:material_ui/material_ui.dart';

import '../../../core/format.dart';
import '../../../services/stats/dashboard_stats.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/local_reels_ui.dart';
import '../dashboard_controller.dart';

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
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    formatWatchDuration(totalMs),
                    style: theme.textTheme.headlineSmall,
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
            const SizedBox(height: 16),
            SizedBox(
              height: 150,
              width: double.infinity,
              child: CustomPaint(
                painter: _ActivityPainter(
                  values: [for (final row in data) row.watchedMs.toDouble()],
                  maxValue: maxMs.toDouble(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  _shortDate(start),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 0.2,
                  ),
                ),
                const Spacer(),
                Text(
                  _shortDate(end),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                    letterSpacing: 0.2,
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

class _ActivityPainter extends CustomPainter {
  _ActivityPainter({required this.values, required this.maxValue});

  final List<double> values;
  final double maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty || size.width <= 0 || size.height <= 0) {
      return;
    }
    final baseline = size.height - 2;
    final top = 6.0;
    final usable = baseline - top;
    final hairline = Paint()
      ..color = AppColors.hairline
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final amber = Paint()
      ..color = AppColors.gold
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final count = values.length;
    final step = count > 1 ? size.width / (count - 1) : size.width;
    final points = <Offset>[];
    for (var i = 0; i < count; i++) {
      final x = count > 1 ? i * step : size.width / 2;
      final factor = maxValue <= 0
          ? 0.0
          : (values[i] / maxValue).clamp(0.0, 1.0);
      final y = baseline - usable * factor;
      points.add(Offset(x, y));
      canvas.drawLine(Offset(x, baseline), Offset(x, y), hairline);
    }

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, amber);

    final last = points.last;
    canvas.drawCircle(last, 3, Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(covariant _ActivityPainter oldDelegate) {
    return oldDelegate.values != values || oldDelegate.maxValue != maxValue;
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
