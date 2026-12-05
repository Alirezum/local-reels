import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../data/media/media_repository.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/stats/dashboard_stats.dart';
import '../../theme/app_theme.dart';
import 'dashboard_controller.dart';
import 'widgets/activity_chart.dart';
import 'widgets/folder_chart.dart';
import 'widgets/stat_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.mediaRepository,
    required this.watchRepository,
    this.clock = const SystemClock(),
    this.controller,
  });

  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final Clock clock;

  /// Optional preloaded controller for tests; production creates its own.
  final DashboardController? controller;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final DashboardController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        DashboardController(
          mediaRepository: widget.mediaRepository,
          watchRepository: widget.watchRepository,
          clock: widget.clock,
        );
    if (!_controller.hasLoaded) {
      unawaited(_controller.load());
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Watch dashboard'),
        actions: [
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              return IconButton(
                tooltip: 'Refresh dashboard',
                onPressed: _controller.loading
                    ? null
                    : () => unawaited(_controller.refresh()),
                icon: _controller.loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
              );
            },
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final stats = _controller.stats;
          if (stats == null) {
            if (_controller.error != null && !_controller.loading) {
              return _DashboardMessage(
                icon: Icons.error_outline,
                title: 'The dashboard could not be loaded',
                body: _controller.error!,
                action: FilledButton(
                  onPressed: () => unawaited(_controller.load()),
                  child: const Text('Try again'),
                ),
              );
            }
            return const Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: AppColors.textSecondary,
                ),
              ),
            );
          }
          return _DashboardBody(controller: _controller, stats: stats);
        },
      ),
    );
  }
}

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({required this.controller, required this.stats});

  final DashboardController controller;
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    final summary = stats.summary;
    final rangeLabel = 'Last ${controller.rangeDays} days';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _SummaryGrid(summary: summary),
        const SizedBox(height: 18),
        if (!stats.hasHistory)
          const _EmptyHistory()
        else ...[
          _SectionHeader(
            title: 'Activity',
            subtitle: '$rangeLabel  ·  summary and top items stay all-time.',
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 7, label: Text('7 days')),
                    ButtonSegment(value: 30, label: Text('30 days')),
                    ButtonSegment(value: 90, label: Text('90 days')),
                  ],
                  selected: {controller.rangeDays},
                  onSelectionChanged: (selection) {
                    unawaited(controller.setRange(selection.first));
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                'Group by',
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.textSecondary),
              ),
              const Spacer(),
              SegmentedButton<DashboardGrouping>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: DashboardGrouping.daily,
                    label: Text('Daily'),
                  ),
                  ButtonSegment(
                    value: DashboardGrouping.weekly,
                    label: Text('Weekly'),
                  ),
                ],
                selected: {controller.grouping},
                onSelectionChanged: (selection) {
                  controller.setGrouping(selection.first);
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          ActivityChart(
            data: controller.activity,
            grouping: controller.grouping,
          ),
          _DataTableTile(
            title: 'Activity data',
            headers: const ['Period', 'Watch time', 'Views'],
            rows: [
              for (final row in controller.activity)
                [
                  controller.grouping == DashboardGrouping.weekly
                      ? 'Week of ${_shortDate(row.day)}'
                      : _shortDate(row.day),
                  formatWatchDuration(row.watchedMs),
                  '${row.views}',
                ],
            ],
          ),
          const SizedBox(height: 22),
          const _SectionHeader(
            title: 'Most watched',
            subtitle: 'All time, top 10 by watch time.',
          ),
          const SizedBox(height: 10),
          if (stats.top.isEmpty)
            const Text(
              'No items have been watched yet.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else
            for (var i = 0; i < stats.top.length; i++)
              _TopItemRow(
                rank: i + 1,
                item: stats.top[i],
                maxWatchedMs: stats.top.first.watchedMs,
              ),
          const SizedBox(height: 22),
          _SectionHeader(
            title: 'Folders',
            subtitle: '$rangeLabel  ·  top-level folders include subfolders.',
          ),
          const SizedBox(height: 10),
          FolderChart(folders: stats.folders),
          _DataTableTile(
            title: 'Folder data',
            headers: const ['Folder', 'Watch time', 'Views'],
            rows: [
              for (final row in stats.folders)
                [
                  row.folder == '(root)' ? 'Root folder' : row.folder,
                  formatWatchDuration(row.watchedMs),
                  '${row.views}',
                ],
            ],
          ),
        ],
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Watched',
                value: formatWatchDuration(summary.totalWatchedMs),
                caption: 'All time',
                icon: Icons.schedule,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Views',
                value: '${summary.totalViews}',
                caption: '30-second sessions',
                icon: Icons.play_circle_outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Items watched',
                value: '${summary.distinctItems}',
                caption: 'With play history',
                icon: Icons.movie_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: StatCard(
                label: 'Average view',
                value: formatWatchDuration(summary.averageMsPerView.round()),
                caption: 'Per view',
                icon: Icons.timelapse,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TopItemRow extends StatelessWidget {
  const _TopItemRow({
    required this.rank,
    required this.item,
    required this.maxWatchedMs,
  });

  final int rank;
  final TopWatchedItem item;
  final int maxWatchedMs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final factor = maxWatchedMs <= 0
        ? 0.0
        : (item.watchedMs / maxWatchedMs).clamp(0.0, 1.0);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.chrome,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.chromeStrong),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 24,
            child: Text(
              '$rank',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 5,
                    color: AppColors.chromeStrong,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: factor,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: accentGradient,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${item.views} ${item.views == 1 ? 'view' : 'views'}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatWatchDuration(item.watchedMs),
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _DataTableTile extends StatelessWidget {
  const _DataTableTile({
    required this.title,
    required this.headers,
    required this.rows,
  });

  final String title;
  final List<String> headers;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 4),
        childrenPadding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
        title: Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        children: [
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No rows in this range.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else ...[
            Row(
              children: [
                for (var i = 0; i < headers.length; i++)
                  Expanded(
                    flex: i == 0 ? 2 : 1,
                    child: Text(
                      headers[i],
                      textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    for (var i = 0; i < row.length; i++)
                      Expanded(
                        flex: i == 0 ? 2 : 1,
                        child: Text(
                          row[i],
                          textAlign: i == 0 ? TextAlign.left : TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.chrome,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.chromeStrong),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.insights_outlined,
            size: 38,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 14),
          Text(
            'No watch history yet',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Play a few videos and come back. Views, watch time, top items, and folder totals are derived from the playback history stored on this device.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Everything stays offline.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _DashboardMessage extends StatelessWidget {
  const _DashboardMessage({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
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
