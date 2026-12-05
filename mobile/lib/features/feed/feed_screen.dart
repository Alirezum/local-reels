import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../data/batch/batch_repository.dart';
import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/photo_manager_source.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/discovery/selection.dart';
import '../../services/playback/playback_progress.dart';
import '../../services/watch/watch_tracker.dart';
import '../../theme/app_theme.dart';
import '../batch/batch_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../settings/hidden_screen.dart';
import '../settings/settings_screen.dart';
import 'feed_controller.dart';
import 'widgets/feed_overlay.dart';
import 'widgets/filter_sheet.dart';
import 'widgets/reel_page.dart';
import 'widgets/round_advance_page.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({
    super.key,
    required this.controller,
    required this.mediaRepository,
    required this.watchRepository,
    required this.batchRepository,
    required this.photoSource,
    required this.onChangeSource,
    required this.onRescan,
    this.indexing = false,
    this.indexed = 0,
    this.total = 0,
    this.indexingError,
    this.clock = const SystemClock(),
  });

  final FeedController controller;
  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final BatchRepository batchRepository;
  final PhotoManagerSource photoSource;
  final VoidCallback onChangeSource;
  final Future<void> Function()? onRescan;
  final bool indexing;
  final int indexed;
  final int total;
  final String? indexingError;
  final Clock clock;

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> with WidgetsBindingObserver {
  late final WatchTracker _tracker;
  late PageController _pageController;
  final ValueNotifier<PlaybackProgress?> _progress =
      ValueNotifier<PlaybackProgress?>(null);
  Timer? _tickTimer;
  int _roundId = 0;
  bool _appActive = true;
  bool _atRoundGate = false;
  bool _advancingRound = false;
  String? _nextRoundError;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.controller.index);
    _roundId = widget.controller.roundId;
    _tracker = WatchTracker(
      clock: widget.clock,
      onEvent: widget.watchRepository.append,
    );
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_tracker.tick());
    });
  }

  @override
  void didUpdateWidget(covariant FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _roundId = widget.controller.roundId;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final active = state == AppLifecycleState.resumed;
    if (active == _appActive) {
      return;
    }
    setState(() => _appActive = active);
    if (!active) {
      unawaited(_tracker.pause());
    } else {
      final rescan = widget.onRescan;
      if (rescan != null) {
        unawaited(rescan());
      }
    }
  }

  void _onControllerChanged() {
    if (!mounted) {
      return;
    }
    if (widget.controller.roundId != _roundId) {
      _roundId = widget.controller.roundId;
      _progress.value = null;
      if (_atRoundGate || _advancingRound) {
        _atRoundGate = false;
        _advancingRound = false;
        _nextRoundError = null;
      }
      _jumpToCurrent();
    } else {
      final page = _pageController.hasClients
          ? (_pageController.page?.round() ?? 0)
          : 0;
      if (page != widget.controller.index && !_atRoundGate) {
        _progress.value = null;
        _jumpToCurrent();
      }
    }
    setState(() {});
  }

  void _jumpToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) {
        return;
      }
      final target = widget.controller.index;
      if (_pageController.page?.round() != target) {
        _pageController.jumpToPage(target);
      }
    });
  }

  void _onPageChanged(int index) {
    _progress.value = null;
    unawaited(_tracker.pause());
    final gate = index >= widget.controller.items.length;
    if (gate) {
      if (!_atRoundGate) {
        setState(() => _atRoundGate = true);
      }
      unawaited(_startNextRound());
      return;
    }
    if (_atRoundGate) {
      setState(() => _atRoundGate = false);
    }
    widget.controller.setIndex(index);
  }

  Future<void> _startNextRound() async {
    if (_advancingRound) {
      return;
    }
    final startRound = widget.controller.roundId;
    setState(() {
      _advancingRound = true;
      _nextRoundError = null;
    });
    try {
      await widget.controller.advance();
    } catch (error) {
      if (mounted) {
        setState(() => _nextRoundError = error.toString());
      }
    }
    if (!mounted) {
      return;
    }
    final failed =
        widget.controller.roundId == startRound &&
        widget.controller.index >= widget.controller.items.length - 1;
    setState(() {
      _advancingRound = false;
      _nextRoundError = failed
          ? (widget.controller.error ?? 'The next round could not be prepared.')
          : null;
    });
  }

  void _onPlayingChanged(bool playing, String assetId) {
    if (playing && widget.controller.current?.assetId == assetId) {
      unawaited(_tracker.start(assetId));
    } else {
      unawaited(_tracker.pause());
    }
  }

  void _onItemError(MediaItem item) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Skipped "${item.displayName}": cannot play offline.'),
        duration: const Duration(seconds: 3),
      ),
    );
    unawaited(widget.controller.markBrokenAndSkip());
  }

  Future<void> _openSettings() async {
    final changeSource = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          controller: widget.controller,
          mediaRepository: widget.mediaRepository,
          watchRepository: widget.watchRepository,
          batchRepository: widget.batchRepository,
          photoSource: widget.photoSource,
          onRescan: widget.onRescan,
          clock: widget.clock,
        ),
      ),
    );
    if (changeSource == true && mounted) {
      widget.onChangeSource();
    }
  }

  Future<void> _openFilters() {
    return FilterSheet.show(context, widget.controller);
  }

  Future<void> _openBatch() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => BatchScreen(
          source: widget.controller.source,
          mediaRepository: widget.mediaRepository,
          watchRepository: widget.watchRepository,
          batchRepository: widget.batchRepository,
          settings: widget.controller.settings,
          photoSource: widget.photoSource,
          clock: widget.clock,
        ),
      ),
    );
    if (mounted) {
      unawaited(widget.controller.load(preserveCurrent: true));
    }
  }

  Future<void> _openDashboard() {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DashboardScreen(
          mediaRepository: widget.mediaRepository,
          watchRepository: widget.watchRepository,
          clock: widget.clock,
        ),
      ),
    );
  }

  Future<void> _openHidden() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => HiddenScreen(
          mediaRepository: widget.mediaRepository,
          photoSource: widget.photoSource,
        ),
      ),
    );
    if (mounted) {
      unawaited(widget.controller.load(preserveCurrent: true));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickTimer?.cancel();
    widget.controller.removeListener(_onControllerChanged);
    unawaited(_tracker.pause());
    _progress.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    if (controller.loading && controller.items.isEmpty) {
      return const _FeedLoading();
    }
    if (controller.error != null && controller.items.isEmpty) {
      return _FeedMessage(
        icon: Icons.error_outline,
        title: 'The feed could not be loaded',
        body: controller.error!,
        actions: [
          FilledButton(
            onPressed: () => controller.load(),
            child: const Text('Try again'),
          ),
        ],
      );
    }
    if (controller.items.isEmpty) {
      return _emptyState();
    }

    final item = controller.current;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            onPageChanged: _onPageChanged,
            itemCount: controller.items.length + 1,
            itemBuilder: (context, index) {
              if (index >= controller.items.length) {
                return RoundAdvancePage(
                  key: const Key('feed-round-gate'),
                  title: 'Starting the next round',
                  message: 'A fresh pass through your eligible media is being prepared.',
                  loading: _advancingRound || _nextRoundError == null,
                  error: _nextRoundError,
                  onRetry: () => unawaited(_startNextRound()),
                );
              }
              final pageItem = controller.items[index];
              return ReelPage(
                key: ValueKey(pageItem.assetId),
                item: pageItem,
                active: index == controller.index && !_atRoundGate,
                appActive: _appActive,
                muted: controller.muted,
                photoSource: widget.photoSource,
                progress: _progress,
                onPlayingChanged: _onPlayingChanged,
                onError: _onItemError,
              );
            },
          ),
          if (item != null && !_atRoundGate)
            FeedOverlay(
              item: item,
              muted: controller.muted,
              order: controller.order,
              progress: _progress,
              onToggleMute: () => unawaited(controller.toggleMute()),
              onToggleFavorite: () => unawaited(controller.toggleFavorite()),
              onHide: () => unawaited(controller.hideActive()),
              onToggleOrder: () => unawaited(
                controller.setOrder(
                  controller.order == FeedOrder.weighted
                      ? FeedOrder.random
                      : FeedOrder.weighted,
                ),
              ),
              onSettings: () => unawaited(_openSettings()),
              onFilters: () => unawaited(_openFilters()),
              onBatch: () => unawaited(_openBatch()),
              onDashboard: () => unawaited(_openDashboard()),
              filterActive: controller.filterActive,
              activeFilterCount:
                  controller.filter.folders.length +
                  (controller.filter.favoritesOnly ? 1 : 0),
              indexing: widget.indexing,
              indexed: widget.indexed,
              total: widget.total,
              indexingError: widget.indexingError,
            ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final controller = widget.controller;
    if (controller.filteredEmpty) {
      return _FeedMessage(
        icon: Icons.filter_alt_off_outlined,
        title: 'No media matches these filters',
        body: 'Every eligible item was filtered out. Clear the filters to return to the full feed, or choose different folders.',
        actions: [
          FilledButton(
            onPressed: () => unawaited(controller.clearFilters()),
            child: const Text('Clear filters'),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => unawaited(_openFilters()),
            child: const Text('Change filters'),
          ),
        ],
      );
    }
    if (widget.indexing) {
      return _FeedMessage(
        icon: Icons.hourglass_empty,
        title: 'Indexing your library',
        body: widget.total > 0
            ? 'Found ${widget.indexed} of ${widget.total} items so far. The feed will open as soon as the first videos or photos are ready.'
            : 'Looking for videos and photos on this device…',
        showProgress: true,
      );
    }
    return _FeedMessage(
      icon: Icons.video_library_outlined,
      title: 'Nothing to watch',
      body: 'There are no available videos or photos in this source. You can choose another source or restore hidden items.',
      actions: [
        FilledButton(
          onPressed: widget.onChangeSource,
          child: const Text('Choose another source'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => unawaited(_openHidden()),
          child: const Text('Hidden items'),
        ),
        if (widget.onRescan != null) ...[
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => unawaited(widget.onRescan!()),
            child: const Text('Rescan library'),
          ),
        ],
      ],
    );
  }
}

class _FeedLoading extends StatelessWidget {
  const _FeedLoading();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FeedMessage extends StatelessWidget {
  const _FeedMessage({
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
    this.showProgress = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;
  final bool showProgress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.chrome,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.chromeStrong),
                  ),
                  child: Icon(icon, size: 30, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 22),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (showProgress) ...[
                  const SizedBox(height: 22),
                  const SizedBox(
                    width: 180,
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: AppColors.pink,
                      backgroundColor: AppColors.chromeStrong,
                    ),
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  ...actions,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
