import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../core/clock.dart';
import '../../data/batch/batch_repository.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/photo_manager_source.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/discovery/selection.dart';
import '../../theme/app_theme.dart';
import '../../widgets/local_reels_ui.dart';
import '../batch/batch_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../feed/feed_controller.dart';
import '../feed/widgets/filter_sheet.dart';
import 'hidden_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
    required this.mediaRepository,
    required this.watchRepository,
    required this.batchRepository,
    required this.photoSource,
    this.onRescan,
    this.clock = const SystemClock(),
  });

  final FeedController controller;
  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final BatchRepository batchRepository;
  final PhotoManagerSource photoSource;
  final Future<void> Function()? onRescan;
  final Clock clock;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: AppColors.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
              children: [
                _SettingsTopBar(onBack: () => Navigator.of(context).pop()),
                const SizedBox(height: 22),
                Text(
                  'Settings',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Your source, playback, and local library.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 28),
                const AppSectionLabel('Source'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: const Icon(Icons.photo_library_outlined),
                    title: Text(controller.source.displayName),
                    subtitle: Text(
                      [
                        controller.source.kindLabel,
                        if (controller.source.isFolder) 'includes subfolders',
                        controller.source.permissionLabel,
                      ].join('  ·  '),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onTap: () => unawaited(_changeSource(context)),
                  ),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('Filters'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(
                      controller.filterActive
                          ? Icons.filter_alt
                          : Icons.filter_alt_outlined,
                      color: controller.filterActive
                          ? AppColors.gold
                          : AppColors.textSecondary,
                    ),
                    title: const Text('Feed filters'),
                    subtitle: Text(_filterSummary(controller)),
                    trailing: const Icon(
                      Icons.chevron_right,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onTap: () =>
                        unawaited(FilterSheet.show(context, controller)),
                  ),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('Watch'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.movie_filter_outlined),
                        title: const Text('Daily batch'),
                        subtitle: const Text(
                          'A fixed set of random media for today, including actions.',
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        onTap: () => unawaited(_openBatch(context)),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.insights_outlined),
                        title: const Text('Watch dashboard'),
                        subtitle: const Text(
                          'All-time totals, activity, top items, and folders.',
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        onTap: () => unawaited(_openDashboard(context)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('Playback'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    secondary: Icon(
                      controller.muted
                          ? Icons.volume_off_rounded
                          : Icons.volume_up_rounded,
                    ),
                    title: const Text('Mute videos'),
                    subtitle: const Text(
                      'Applies to every video and is remembered.',
                    ),
                    value: controller.muted,
                    onChanged: (_) => unawaited(controller.toggleMute()),
                  ),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('Discovery order'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _OrderRow(
                        icon: Icons.auto_awesome_outlined,
                        title: 'Less watched first',
                        selected: controller.order == FeedOrder.weighted,
                        onTap: () =>
                            unawaited(controller.setOrder(FeedOrder.weighted)),
                      ),
                      const Divider(height: 1, indent: 56),
                      _OrderRow(
                        icon: Icons.shuffle_rounded,
                        title: 'Random',
                        selected: controller.order == FeedOrder.random,
                        onTap: () =>
                            unawaited(controller.setOrder(FeedOrder.random)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  controller.order == FeedOrder.weighted
                      ? 'Never-watched media appears first on average; heavily watched media stays eligible but appears later.'
                      : 'Every eligible item is equally likely at every position.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary, height: 1.4),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('Library'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.visibility_off_outlined),
                        title: const Text('Hidden items'),
                        subtitle: const Text(
                          'Review and restore media you hid.',
                        ),
                        trailing: const Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                        onTap: () => unawaited(_openHidden(context)),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.refresh),
                        title: const Text('Refresh feed'),
                        subtitle: const Text(
                          'Rebuild the current round from local data.',
                        ),
                        onTap: () =>
                            unawaited(controller.load(preserveCurrent: true)),
                      ),
                      if (onRescan != null) ...[
                        const Divider(height: 1, indent: 56),
                        ListTile(
                          leading: const Icon(Icons.sync),
                          title: const Text('Rescan library'),
                          subtitle: const Text(
                            'Look for new and removed media in the active source.',
                          ),
                          onTap: () => unawaited(onRescan!()),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const AppSectionLabel('About'),
                const SizedBox(height: 8),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      const ListTile(
                        leading: Icon(Icons.lock_outline),
                        title: Text('Offline only'),
                        subtitle: Text(
                          'No account, no server, and no network requests. Media is read-only.',
                        ),
                      ),
                      const Divider(height: 1, indent: 56),
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: const Text(AppInfo.name),
                        subtitle: Text(
                          'Version ${AppInfo.versionLabel}  ·  Reels MVP',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openHidden(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HiddenScreen(
          mediaRepository: mediaRepository,
          photoSource: photoSource,
          muted: controller.muted,
        ),
      ),
    );
    if (context.mounted) {
      unawaited(controller.load(preserveCurrent: true));
    }
  }

  Future<void> _openDashboard(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DashboardScreen(
          mediaRepository: mediaRepository,
          watchRepository: watchRepository,
          clock: clock,
        ),
      ),
    );
  }

  Future<void> _openBatch(BuildContext context) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BatchScreen(
          source: controller.source,
          mediaRepository: mediaRepository,
          watchRepository: watchRepository,
          batchRepository: batchRepository,
          settings: controller.settings,
          photoSource: photoSource,
          clock: clock,
        ),
      ),
    );
    if (context.mounted) {
      unawaited(controller.load(preserveCurrent: true));
    }
  }

  String _filterSummary(FeedController controller) {
    final folders = controller.filter.folders.length;
    final parts = <String>[
      folders == 0
          ? 'All folders'
          : '$folders ${folders == 1 ? 'folder' : 'folders'}',
      if (controller.filter.favoritesOnly) 'favorites only',
    ];
    return parts.join('  ·  ');
  }

  Future<void> _changeSource(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Change source?'),
          content: const Text(
            'Your favorites, hidden items, and watch history stay on this device. The feed will use the new source.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Change'),
            ),
          ],
        );
      },
    );
    if (confirmed == true && context.mounted) {
      Navigator.of(context).pop(true);
    }
  }
}

class _SettingsTopBar extends StatelessWidget {
  const _SettingsTopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.arrow_back,
          semanticLabel: 'Back',
          onTap: onBack,
        ),
        const Expanded(child: Center(child: LocalReelsWordmark())),
        const SizedBox(width: 44),
      ],
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? AppColors.gold : AppColors.textSecondary,
      ),
      title: Text(title),
      trailing: Icon(
        selected ? Icons.check_circle : Icons.circle_outlined,
        color: selected ? AppColors.gold : AppColors.hairline,
        size: 20,
      ),
      onTap: onTap,
    );
  }
}
