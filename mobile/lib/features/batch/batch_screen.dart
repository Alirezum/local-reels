import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock.dart';
import '../../data/batch/batch_repository.dart';
import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/media_source.dart';
import '../../data/media/photo_manager_source.dart';
import '../../data/settings/settings_store.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/playback/playback_progress.dart';
import '../../services/watch/watch_tracker.dart';
import '../../theme/app_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../feed/widgets/playback_scrubber.dart';
import '../feed/widgets/reel_page.dart';
import '../feed/widgets/round_advance_page.dart';
import 'batch_controller.dart';

class BatchScreen extends StatefulWidget {
  const BatchScreen({
    super.key,
    required this.source,
    required this.mediaRepository,
    required this.watchRepository,
    required this.batchRepository,
    required this.settings,
    required this.photoSource,
    this.clock = const SystemClock(),
    this.controller,
  });

  final MediaSource source;
  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final BatchRepository batchRepository;
  final SettingsStore settings;
  final PhotoManagerSource photoSource;
  final Clock clock;

  /// Optional preloaded controller for tests; production creates its own.
  final BatchController? controller;

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> with WidgetsBindingObserver {
  late final BatchController _controller;
  late final bool _ownsController;
  late final WatchTracker _tracker;
  late PageController _pageController;
  final ValueNotifier<PlaybackProgress?> _progress =
      ValueNotifier<PlaybackProgress?>(null);
  Timer? _tickTimer;
  bool _appActive = true;
  bool _atPassGate = false;
  bool _advancingPass = false;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _controller =
        widget.controller ??
        BatchController(
          source: widget.source,
          mediaRepository: widget.mediaRepository,
          batchRepository: widget.batchRepository,
          settings: widget.settings,
          clock: widget.clock,
        );
    if (!_controller.hasLoaded) {
      unawaited(_controller.load());
    }
    _pageController = PageController(initialPage: _controller.index);
    _tracker = WatchTracker(
      clock: widget.clock,
      onEvent: widget.watchRepository.append,
    );
    _controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addObserver(this);
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      unawaited(_tracker.tick());
    });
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
    }
  }

  void _onControllerChanged() {
    if (!mounted) {
      return;
    }
    if (_controller.phase != BatchPhase.feed) {
      unawaited(_tracker.pause());
    } else if (_pageController.hasClients) {
      final page = _pageController.page?.round() ?? 0;
      if (page != _controller.index) {
        _progress.value = null;
        _atPassGate = false;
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
      final target = _controller.index;
      if (_pageController.page?.round() != target) {
        _pageController.jumpToPage(target);
      }
    });
  }

  void _onPageChanged(int index) {
    _progress.value = null;
    unawaited(_tracker.pause());
    final gate = index >= _controller.items.length;
    if (gate) {
      if (!_atPassGate) {
        setState(() => _atPassGate = true);
      }
      _advancePass();
      return;
    }
    if (_atPassGate) {
      setState(() => _atPassGate = false);
    }
    _controller.setIndex(index);
  }

  void _advancePass() {
    if (_advancingPass || _controller.items.isEmpty) {
      return;
    }
    _advancingPass = true;
    _controller.advance();
    _advancingPass = false;
  }

  void _onPlayingChanged(bool playing, String assetId) {
    if (playing && _controller.current?.assetId == assetId) {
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
    unawaited(_controller.markBrokenAndSkip());
  }

  void _close() {
    if (_controller.phase == BatchPhase.setup && _controller.canCancelSetup) {
      _controller.cancelSetup();
      return;
    }
    Navigator.of(context).pop();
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tickTimer?.cancel();
    _controller.removeListener(_onControllerChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    unawaited(_tracker.pause());
    _progress.dispose();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return switch (_controller.phase) {
          BatchPhase.loading => _BatchShell(
            title: 'Daily batch',
            onBack: () => Navigator.of(context).pop(),
            child: const _BatchLoading(),
          ),
          BatchPhase.error => _BatchShell(
            title: 'Daily batch',
            onBack: () => Navigator.of(context).pop(),
            child: _BatchError(
              message: _controller.error ?? 'Unknown error',
              onRetry: () => unawaited(_controller.load()),
            ),
          ),
          BatchPhase.setup => _BatchSetupScreen(
            controller: _controller,
            onClose: _close,
          ),
          BatchPhase.choice => _BatchChoiceScreen(
            controller: _controller,
            onClose: () => Navigator.of(context).pop(),
          ),
          BatchPhase.feed => _buildFeed(context),
          BatchPhase.empty => _BatchEmptyScreen(
            controller: _controller,
            onClose: () => Navigator.of(context).pop(),
            onNewSet: _controller.openSetup,
            onAddRandom: () => unawaited(_controller.addRandom()),
            onDashboard: () => unawaited(_openDashboard()),
          ),
        };
      },
    );
  }

  Widget _buildFeed(BuildContext context) {
    final controller = _controller;
    final item = controller.current;
    if (item == null) {
      return _BatchEmptyScreen(
        controller: controller,
        onClose: () => Navigator.of(context).pop(),
        onNewSet: controller.openSetup,
        onAddRandom: () => unawaited(controller.addRandom()),
        onDashboard: () => unawaited(_openDashboard()),
      );
    }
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
                  key: const Key('batch-pass-gate'),
                  title: 'Starting another pass',
                  message:
                      'The same daily set is being shuffled for another pass.',
                  loading: true,
                  error: null,
                  onRetry: _advancePass,
                  batch: true,
                );
              }
              final pageItem = controller.items[index];
              return ReelPage(
                key: ValueKey(pageItem.assetId),
                item: pageItem,
                active: index == controller.index && !_atPassGate,
                appActive: _appActive,
                muted: controller.muted,
                photoSource: widget.photoSource,
                progress: _progress,
                onPlayingChanged: _onPlayingChanged,
                onError: _onItemError,
              );
            },
          ),
          _BatchTopBar(
            controller: controller,
            onBack: () => Navigator.of(context).pop(),
            onNewSet: controller.openSetup,
          ),
          if (!_atPassGate)
            Positioned(
              right: 14,
              bottom: 26,
              child: SafeArea(
                top: false,
                child: _BatchActionRail(
                  item: item,
                  muted: controller.muted,
                  busy: controller.busy,
                  onDashboard: () => unawaited(_openDashboard()),
                  onToggleMute: () => unawaited(controller.toggleMute()),
                  onToggleFavorite: () =>
                      unawaited(controller.toggleFavorite()),
                  onHide: () => unawaited(controller.hideActive()),
                  onRemove: () => unawaited(controller.removeActive()),
                ),
              ),
            ),
          if (!_atPassGate)
            Positioned(
              left: 20,
              right: 92,
              bottom: 28,
              child: SafeArea(
                top: false,
                child: _BatchCaption(item: item, progress: _progress),
              ),
            ),
        ],
      ),
    );
  }
}

class _BatchShell extends StatelessWidget {
  const _BatchShell({
    required this.title,
    required this.onBack,
    required this.child,
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: child,
    );
  }
}

class _BatchSetupScreen extends StatefulWidget {
  const _BatchSetupScreen({required this.controller, required this.onClose});

  final BatchController controller;
  final VoidCallback onClose;

  @override
  State<_BatchSetupScreen> createState() => _BatchSetupScreenState();
}

class _BatchSetupScreenState extends State<_BatchSetupScreen> {
  late final TextEditingController _sizeController;
  String? _folder;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _sizeController = TextEditingController(
      text: '${widget.controller.defaultSize}',
    );
    _folder = widget.controller.defaultFolder;
    if (_folder != null &&
        !widget.controller.folderOptions.any(
          (option) => option.name == _folder,
        )) {
      _folder = null;
    }
  }

  @override
  void dispose() {
    _sizeController.dispose();
    super.dispose();
  }

  void _start() {
    final parsed = int.tryParse(_sizeController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 500) {
      setState(() => _localError = 'Enter a whole number from 1 to 500.');
      return;
    }
    setState(() => _localError = null);
    unawaited(widget.controller.createNew(parsed, _folder));
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final options = controller.folderOptions;
    final error = _localError ?? controller.actionError;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily batch'),
        leading: IconButton(
          tooltip: controller.canCancelSetup ? 'Cancel setup' : 'Back',
          onPressed: widget.onClose,
          icon: Icon(
            controller.canCancelSetup ? Icons.close : Icons.arrow_back,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              'New batch for ${controller.today}',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              'Pick how many random items to watch today. The set stays fixed until you start a new one.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary, height: 1.45),
            ),
            const SizedBox(height: 24),
            TextField(
              key: const Key('batch-size-field'),
              controller: _sizeController,
              enabled: !controller.busy,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Items',
                helperText: '1 to 500',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              key: const Key('batch-folder-field'),
              initialValue: _folder ?? '',
              decoration: const InputDecoration(
                labelText: 'From',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem(value: '', child: Text('Whole library')),
                for (final option in options)
                  DropdownMenuItem(
                    value: option.name,
                    child: Text(
                      option.name == '(root)'
                          ? 'Root folder (${option.count})'
                          : '${option.name} (${option.count})',
                    ),
                  ),
              ],
              onChanged: controller.busy
                  ? null
                  : (value) {
                      setState(() {
                        _folder = value == null || value.isEmpty ? null : value;
                      });
                    },
            ),
            if (error != null) ...[
              const SizedBox(height: 16),
              Text(
                error,
                key: const Key('batch-error'),
                style: const TextStyle(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: 26),
            FilledButton.icon(
              key: const Key('batch-start'),
              onPressed: controller.busy ? null : _start,
              icon: controller.busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow_rounded),
              label: Text(controller.busy ? 'Picking…' : 'Start batch'),
            ),
            if (controller.canCancelSetup) ...[
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: controller.busy ? null : widget.onClose,
                child: const Text('Cancel'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BatchChoiceScreen extends StatelessWidget {
  const _BatchChoiceScreen({required this.controller, required this.onClose});

  final BatchController controller;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final previous = controller.previous;
    final count = previous?.assetIds.length ?? 0;
    final folder = previous?.folder;
    final scope = folder == null || folder.isEmpty
        ? 'the whole library'
        : folder == '(root)'
        ? 'the root folder'
        : '“$folder”';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily batch'),
        leading: IconButton(
          tooltip: 'Back to full feed',
          onPressed: onClose,
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  "Today's batch",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Text(
                  previous == null
                      ? 'Start a new batch for today.'
                      : 'Last time (${previous.date}): $count ${count == 1 ? 'item' : 'items'} from $scope.\nContinue with those or start a fresh random set?',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary, height: 1.5),
                ),
                if (controller.actionError != null) ...[
                  const SizedBox(height: 14),
                  Text(
                    controller.actionError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                ],
                const SizedBox(height: 26),
                FilledButton(
                  key: const Key('batch-continue'),
                  onPressed: controller.busy
                      ? null
                      : () => unawaited(controller.continueLast()),
                  child: Text(
                    controller.busy ? 'Loading…' : 'Continue last time',
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  key: const Key('batch-new-set'),
                  onPressed: controller.busy ? null : controller.openSetup,
                  child: const Text('New set'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: controller.busy ? null : onClose,
                  child: const Text('Back to full feed'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BatchEmptyScreen extends StatelessWidget {
  const _BatchEmptyScreen({
    required this.controller,
    required this.onClose,
    required this.onNewSet,
    required this.onAddRandom,
    required this.onDashboard,
  });

  final BatchController controller;
  final VoidCallback onClose;
  final VoidCallback onNewSet;
  final VoidCallback onAddRandom;
  final VoidCallback onDashboard;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily batch'),
        leading: IconButton(
          tooltip: 'Back to full feed',
          onPressed: onClose,
          icon: const Icon(Icons.arrow_back),
        ),
        actions: [
          IconButton(
            tooltip: 'Watch dashboard',
            onPressed: onDashboard,
            icon: const Icon(Icons.insights_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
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
                  child: const Icon(
                    Icons.playlist_remove_rounded,
                    size: 30,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  "Today's batch is empty",
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  'Files may have been hidden, removed, or taken out of this batch. Start over or add one random item from the same scope.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary, height: 1.45),
                ),
                if (controller.actionError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    controller.actionError!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.danger),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  key: const Key('batch-empty-new-set'),
                  onPressed: controller.busy ? null : onNewSet,
                  child: const Text('Start a new set'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  key: const Key('batch-empty-add'),
                  onPressed: controller.busy ? null : onAddRandom,
                  child: Text(
                    controller.busy ? 'Adding…' : 'Add a random item',
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: controller.busy ? null : onClose,
                  child: const Text('Back to full feed'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BatchLoading extends StatelessWidget {
  const _BatchLoading();

  @override
  Widget build(BuildContext context) {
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
}

class _BatchError extends StatelessWidget {
  const _BatchError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 36, color: AppColors.danger),
            const SizedBox(height: 14),
            Text(
              'The batch could not be loaded',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 18),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

class _BatchTopBar extends StatelessWidget {
  const _BatchTopBar({
    required this.controller,
    required this.onBack,
    required this.onNewSet,
  });

  final BatchController controller;
  final VoidCallback onBack;
  final VoidCallback onNewSet;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Column(
            children: [
              Row(
                children: [
                  _BatchCircleButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back to full feed',
                    onTap: onBack,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.chrome.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.chromeStrong),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.playlist_play_rounded,
                            size: 16,
                            color: AppColors.pink,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${controller.positionLabel}  ·  ${controller.scopeLabel}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _BatchCircleButton(
                    key: const Key('batch-add-random'),
                    icon: Icons.add,
                    semanticLabel: 'Add a random item',
                    onTap: controller.busy
                        ? null
                        : () => unawaited(controller.addRandom()),
                  ),
                  const SizedBox(width: 8),
                  _BatchCircleButton(
                    key: const Key('batch-feed-new-set'),
                    icon: Icons.restart_alt_rounded,
                    semanticLabel: 'Start a new set',
                    onTap: onNewSet,
                  ),
                ],
              ),
              if (controller.actionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: GestureDetector(
                    onTap: controller.clearActionError,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.danger.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Text(
                        controller.actionError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BatchActionRail extends StatelessWidget {
  const _BatchActionRail({
    required this.item,
    required this.muted,
    required this.busy,
    required this.onDashboard,
    required this.onToggleMute,
    required this.onToggleFavorite,
    required this.onHide,
    required this.onRemove,
  });

  final MediaItem item;
  final bool muted;
  final bool busy;
  final VoidCallback onDashboard;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleFavorite;
  final VoidCallback onHide;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BatchCircleButton(
          icon: Icons.insights_outlined,
          semanticLabel: 'Watch dashboard',
          onTap: onDashboard,
        ),
        const SizedBox(height: 12),
        _BatchCircleButton(
          icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
          semanticLabel: muted ? 'Unmute videos' : 'Mute videos',
          onTap: onToggleMute,
        ),
        const SizedBox(height: 12),
        _BatchCircleButton(
          key: const Key('batch-favorite'),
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
        _BatchCircleButton(
          key: const Key('batch-hide'),
          icon: Icons.visibility_off_outlined,
          semanticLabel: 'Hide this item',
          onTap: onHide,
        ),
        const SizedBox(height: 12),
        _BatchCircleButton(
          key: const Key('batch-remove'),
          icon: Icons.remove_circle_outline,
          semanticLabel: "Remove from today's batch",
          onTap: busy ? null : onRemove,
        ),
      ],
    );
  }
}

class _BatchCaption extends StatelessWidget {
  const _BatchCaption({required this.item, required this.progress});

  final MediaItem item;
  final ValueListenable<PlaybackProgress?> progress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = <String>[item.mediaType.label];
    if (item.isVideo && item.durationMs > 0) {
      final minutes = item.duration.inMinutes;
      final seconds = item.duration.inSeconds
          .remainder(60)
          .toString()
          .padLeft(2, '0');
      parts.add('$minutes:$seconds');
    }
    if (item.albumPath.isNotEmpty) {
      parts.add(item.albumPath);
    }
    return Column(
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
          parts.join('  ·  '),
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
    );
  }
}

class _BatchCircleButton extends StatelessWidget {
  const _BatchCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    this.iconColor = Colors.white,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: AppColors.chrome.withValues(alpha: 0.86),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: iconColor),
          ),
        ),
      ),
    );
  }
}
