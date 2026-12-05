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
          appBar: AppBar(title: const Text('Settings')),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              const _SectionHeader('Source'),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: Text(controller.source.displayName),
                subtitle: Text(
                  [
                    controller.source.kindLabel,
                    if (controller.source.isFolder) 'includes subfolders',
                    controller.source.permissionLabel,
                  ].join('  ·  '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_changeSource(context)),
              ),
              const Divider(height: 1),
              const _SectionHeader('Filters'),
              ListTile(
                leading: Icon(
                  controller.filterActive
                      ? Icons.filter_alt
                      : Icons.filter_alt_outlined,
                ),
                title: const Text('Feed filters'),
                subtitle: Text(_filterSummary(controller)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(FilterSheet.show(context, controller)),
              ),
              const Divider(height: 1),
              const _SectionHeader('Watch'),
              ListTile(
                leading: const Icon(Icons.playlist_play_rounded),
                title: const Text('Daily batch'),
                subtitle: const Text(
                  'A fixed set of random media for today, including actions.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_openBatch(context)),
              ),
              ListTile(
                leading: const Icon(Icons.insights_outlined),
                title: const Text('Watch dashboard'),
                subtitle: const Text(
                  'All-time totals, activity, top items, and folders.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_openDashboard(context)),
              ),
              const Divider(height: 1),
              const _SectionHeader('Playback'),
              SwitchListTile(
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
              const _SectionHeader('Discovery order'),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SegmentedButton<FeedOrder>(
                  segments: const [
                    ButtonSegment(
                      value: FeedOrder.weighted,
                      label: Text('Less watched first'),
                      icon: Icon(Icons.auto_awesome, size: 16),
                    ),
                    ButtonSegment(
                      value: FeedOrder.random,
                      label: Text('Random'),
                      icon: Icon(Icons.shuffle, size: 16),
                    ),
                  ],
                  selected: {controller.order},
                  onSelectionChanged: (selection) {
                    unawaited(controller.setOrder(selection.first));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  controller.order == FeedOrder.weighted
                      ? 'Never-watched media appears first on average; heavily watched media stays eligible but appears later.'
                      : 'Every eligible item is equally likely at every position.',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary, height: 1.4),
                ),
              ),
              const Divider(height: 1),
              const _SectionHeader('Library'),
              ListTile(
                leading: const Icon(Icons.visibility_off_outlined),
                title: const Text('Hidden items'),
                subtitle: const Text('Review and restore media you hid.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => unawaited(_openHidden(context)),
              ),
              ListTile(
                leading: const Icon(Icons.refresh),
                title: const Text('Refresh feed'),
                subtitle: const Text(
                  'Rebuild the current round from local data.',
                ),
                onTap: () => unawaited(controller.load(preserveCurrent: true)),
              ),
              if (onRescan != null)
                ListTile(
                  leading: const Icon(Icons.sync),
                  title: const Text('Rescan library'),
                  subtitle: const Text(
                    'Look for new and removed media in the active source.',
                  ),
                  onTap: () => unawaited(onRescan!()),
                ),
              const Divider(height: 1),
              const _SectionHeader('About'),
              const ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Offline only'),
                subtitle: Text(
                  'No account, no server, and no network requests. Media is read-only.',
                ),
              ),
              const ListTile(
                leading: Icon(Icons.info_outline),
                title: Text(AppInfo.name),
                subtitle: Text('Version ${AppInfo.versionLabel}  ·  Reels MVP'),
              ),
            ],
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
          backgroundColor: AppColors.chrome,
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 6),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: AppColors.textSecondary,
          letterSpacing: 1.4,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
