import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../core/format.dart';
import '../../data/media/media_repository.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/stats/dashboard_stats.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_reels_ui.dart';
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
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.arrow_back,
                        semanticLabel: 'Back',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Expanded(
                        child: Center(child: LocalReelsWordmark()),
                      ),
                      _RefreshButton(controller: _controller),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(context)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final stats = _controller.stats;
    if (stats == null) {
      if (_controller.error != null && !_controller.loading) {
        return StatusPanel(
          icon: Icons.error_outline,
          iconColor: AppColors.rose,
          title: 'The dashboard could not be loaded',
          body: _controller.error!,
          actions: [
            FilledButton(
              onPressed: () => unawaited(_controller.load()),
              child: const Text('Try again'),
            ),
          ],
        );
      }
      return const Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.gold,
          ),
        ),
      );
    }
    return _DashboardBody(controller: _controller, stats: stats);
  }
}

class _RefreshButton extends StatelessWidget {
  const _RefreshButton({required this.controller});

  final DashboardController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loading) {
      return const SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.gold,
            ),
          ),
        ),
      );
    }
    return CircleIconButton(
      icon: Icons.refresh_rounded,
      semanticLabel: 'Refresh dashboard',
      onTap: () => unawaited(controller.refresh()),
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
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 40),
      children: [
        Text(
          'Watch dashboard',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 8),
        Text(
          "Everything you've watched on this phone.",
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.textSecondary),
        ),
        if (controller.error != null) ...[
          const SizedBox(height: 16),
          _RefreshErrorBanner(
            message: controller.error!,
            onRetry: () => unawaited(controller.refresh()),
          ),
        ],
        const SizedBox(height: 24),
        _SummaryGrid(summary: summary),
        const SizedBox(height: 34),
        if (!stats.hasHistory)
          const _EmptyHistory()
        else ...[
          _SectionHeader(
            title: 'Activity',
            subtitle: '$rangeLabel  ·  summary and top items stay all-time.',
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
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
          const SizedBox(height: 14),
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
          const SizedBox(height: 30),
          const _SectionHeader(
            title: 'Most watched',
            subtitle: 'All time, top 10 by watch time.',
          ),
          const SizedBox(height: 12),
          if (stats.top.isEmpty)
            const Text(
              'No items have been watched yet.',
              style: TextStyle(color: AppColors.textSecondary),
            )
          else
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (var i = 0; i < stats.top.length; i++) ...[
                    _TopItemRow(rank: i + 1, item: stats.top[i]),
                    if (i != stats.top.length - 1) const Divider(height: 1),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 30),
          _SectionHeader(
            title: 'Folders',
            subtitle: '$rangeLabel  ·  top-level folders include subfolders.',
          ),
          const SizedBox(height: 14),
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
        StatCard(
          label: 'Watch time, all time',
          value: formatWatchDuration(summary.totalWatchedMs),
          caption: 'Watched',
          hero: true,
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: StatCard(
                label: 'All-time views',
                value: '${summary.totalViews}',
                caption: 'Every play session',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Items watched',
                value: '${summary.distinctItems}',
                caption: 'With play history',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StatCard(
          label: 'Average view',
          value: formatWatchDuration(summary.averageMsPerView.round()),
          caption: 'Per view',
        ),
      ],
    );
  }
}

class _RefreshErrorBanner extends StatelessWidget {
  const _RefreshErrorBanner({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('dashboard-refresh-error'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.roseSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.roseLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(Icons.error_outline, size: 18, color: AppColors.rose),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Could not refresh the dashboard',
                  style: TextStyle(
                    color: AppColors.rose,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  message,
                  style: const TextStyle(color: AppColors.rose, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onRetry,
            child: const Text(
              'Try again',
              style: TextStyle(color: AppColors.rose),
            ),
          ),
        ],
      ),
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
        Text(title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: theme.textTheme.bodySmall?.copyWith(
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _TopItemRow extends StatelessWidget {
  const _TopItemRow({required this.rank, required this.item});

  final int rank;
  final TopWatchedItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              rank.toString().padLeft(2, '0'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Expanded(
            child: Text(
              item.displayName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatWatchDuration(item.watchedMs),
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppColors.textSecondary,
              letterSpacing: 0.2,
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
          style: theme.textTheme.labelMedium?.copyWith(
            color: AppColors.textSecondary,
            letterSpacing: 0.4,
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
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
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
                            color: i == 0
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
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
    return AppCard(
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.chromeStrong,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.hairline),
            ),
            child: const Icon(
              Icons.insights_outlined,
              size: 24,
              color: AppColors.gold,
            ),
          ),
          const SizedBox(height: 16),
          Text('No watch history yet', style: theme.textTheme.titleMedium),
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
