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
import '../../widgets/local_reels_ui.dart';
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
      backgroundColor: AppColors.canvas,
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
            onDashboard: () => unawaited(_openDashboard()),
            onToggleMute: () => unawaited(controller.toggleMute()),
          ),
          if (!_atPassGate)
            Positioned(
              right: 12,
              bottom: 26,
              child: SafeArea(
                top: false,
                child: _BatchActionRail(
                  item: item,
                  busy: controller.busy,
                  onAddRandom: () => unawaited(controller.addRandom()),
                  onToggleFavorite: () =>
                      unawaited(controller.toggleFavorite()),
                  onHide: () => unawaited(controller.hideActive()),
                  onRemove: () => unawaited(controller.removeActive()),
                ),
              ),
            ),
          if (!_atPassGate)
            Positioned(
              left: 16,
              right: 88,
              bottom: 28,
              child: SafeArea(
                top: false,
                child: _BatchCaption(
                  item: item,
                  positionLabel: controller.positionLabel,
                  progress: _progress,
                  onNewSet: controller.openSetup,
                  onNext: () {
                    final reduceMotion = MediaQuery.of(context)
                        .disableAnimations;
                    if (reduceMotion) {
                      unawaited(
                        _pageController.nextPage(
                          duration: Duration.zero,
                          curve: Curves.linear,
                        ),
                      );
                      return;
                    }
                    unawaited(
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      ),
                    );
                  },
                ),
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
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back',
                    onTap: onBack,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                  ),
                  const SizedBox(width: 44),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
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

  void _adjust(int delta) {
    final current =
        int.tryParse(_sizeController.text.trim()) ??
        widget.controller.defaultSize;
    final next = (current + delta).clamp(1, 500);
    _sizeController.text = '$next';
    _sizeController.selection = TextSelection.collapsed(
      offset: _sizeController.text.length,
    );
    setState(() => _localError = null);
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final options = controller.folderOptions;
    final error = _localError ?? controller.actionError;
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: controller.canCancelSetup
                      ? Icons.close
                      : Icons.arrow_back,
                  semanticLabel: controller.canCancelSetup
                      ? 'Cancel setup'
                      : 'Back',
                  onTap: widget.onClose,
                ),
                const Expanded(child: Center(child: LocalReelsWordmark())),
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'New batch for ${controller.today}',
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Pick how many random items to watch today. The set stays fixed until you start a new one.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary, height: 1.45),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Batch size',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '1 to 500 takes',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.remove,
                        semanticLabel: 'Fewer takes',
                        onTap: controller.busy ? null : () => _adjust(-1),
                        size: 40,
                        iconSize: 18,
                      ),
                      SizedBox(
                        width: 64,
                        child: TextField(
                          key: const Key('batch-size-field'),
                          controller: _sizeController,
                          enabled: !controller.busy,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            filled: false,
                            contentPadding: EdgeInsets.symmetric(vertical: 8),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                          ),
                        ),
                      ),
                      CircleIconButton(
                        icon: Icons.add,
                        semanticLabel: 'More takes',
                        onTap: controller.busy ? null : () => _adjust(1),
                        size: 40,
                        iconSize: 18,
                      ),
                    ],
                  ),
                  const Divider(height: 36),
                  Text('Scope', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    key: const Key('batch-folder-field'),
                    initialValue: _folder ?? '',
                    decoration: const InputDecoration(labelText: 'From'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Whole library'),
                      ),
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
                              _folder = value == null || value.isEmpty
                                  ? null
                                  : value;
                            });
                          },
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      error,
                      key: const Key('batch-error'),
                      style: const TextStyle(color: AppColors.rose),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    key: const Key('batch-start'),
                    onPressed: controller.busy ? null : _start,
                    icon: controller.busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.canvas,
                            ),
                          )
                        : const Icon(Icons.play_arrow_rounded),
                    label: Text(controller.busy ? 'Picking…' : 'Start batch'),
                  ),
                ],
              ),
            ),
            if (controller.canCancelSetup) ...[
              const SizedBox(height: 12),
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
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Row(
              children: [
                CircleIconButton(
                  icon: Icons.arrow_back,
                  semanticLabel: 'Back to full feed',
                  onTap: onClose,
                ),
                const Expanded(child: Center(child: LocalReelsWordmark())),
                const SizedBox(width: 44),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              "Today's batch",
              style: Theme.of(context).textTheme.displaySmall,
            ),
            const SizedBox(height: 8),
            Text(
              previous == null
                  ? 'Start a new batch for today.'
                  : 'Last time (${previous.date}): $count ${count == 1 ? 'item' : 'items'} from $scope.\nContinue with those or start a fresh random set?',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: AppColors.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 24),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilmstripIndicator(count: count, index: 0),
                  const SizedBox(height: 14),
                  Text(
                    '$count ${count == 1 ? 'take' : 'takes'}  ·  $scope',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (controller.actionError != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      controller.actionError!,
                      style: const TextStyle(color: AppColors.rose),
                    ),
                  ],
                  const SizedBox(height: 18),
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
                ],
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
      backgroundColor: AppColors.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientBeam(height: 320),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Row(
                    children: [
                      CircleIconButton(
                        icon: Icons.arrow_back,
                        semanticLabel: 'Back to full feed',
                        onTap: onClose,
                      ),
                      const Expanded(
                        child: Center(child: LocalReelsWordmark()),
                      ),
                      CircleIconButton(
                        icon: Icons.insights_outlined,
                        semanticLabel: 'Watch dashboard',
                        onTap: onDashboard,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: StatusPanel(
                    icon: Icons.movie_filter_outlined,
                    title: "Today's batch is empty",
                    body: 'Files may have been hidden, removed, or taken out of this batch. Start over or add one random item from the same scope.',
                    actions: [
                      if (controller.actionError != null) ...[
                        Text(
                          controller.actionError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.rose),
                        ),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        width: 280,
                        child: FilledButton(
                          key: const Key('batch-empty-new-set'),
                          onPressed: controller.busy ? null : onNewSet,
                          child: const Text('Start a new set'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: 280,
                        child: OutlinedButton(
                          key: const Key('batch-empty-add'),
                          onPressed: controller.busy ? null : onAddRandom,
                          child: Text(
                            controller.busy ? 'Adding…' : 'Add a random item',
                          ),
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
              ],
            ),
          ),
        ],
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
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.gold),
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
    return StatusPanel(
      icon: Icons.error_outline,
      iconColor: AppColors.rose,
      title: 'The batch could not be loaded',
      body: message,
      actions: [
        FilledButton(onPressed: onRetry, child: const Text('Try again')),
      ],
    );
  }
}

class _BatchTopBar extends StatelessWidget {
  const _BatchTopBar({
    required this.controller,
    required this.onBack,
    required this.onDashboard,
    required this.onToggleMute,
  });

  final BatchController controller;
  final VoidCallback onBack;
  final VoidCallback onDashboard;
  final VoidCallback onToggleMute;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              Row(
                children: [
                  CircleIconButton(
                    icon: Icons.arrow_back,
                    semanticLabel: 'Back to full feed',
                    onTap: onBack,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: LocalReelsWordmark()),
                  CircleIconButton(
                    icon: controller.muted
                        ? Icons.volume_off_rounded
                        : Icons.volume_up_rounded,
                    semanticLabel: controller.muted
                        ? 'Unmute videos'
                        : 'Mute videos',
                    onTap: onToggleMute,
                    active: !controller.muted,
                  ),
                  const SizedBox(width: 8),
                  CircleIconButton(
                    icon: Icons.insights_outlined,
                    semanticLabel: 'Watch dashboard',
                    onTap: onDashboard,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  FilmstripIndicator(
                    count: controller.items.length,
                    index: controller.index,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    controller.positionLabel,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textPrimary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      controller.scopeLabel.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.9,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              if (controller.actionError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: GestureDetector(
                    onTap: controller.clearActionError,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.roseSoft,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.roseLine),
                      ),
                      child: Text(
                        controller.actionError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.rose,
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
    required this.busy,
    required this.onAddRandom,
    required this.onToggleFavorite,
    required this.onHide,
    required this.onRemove,
  });

  final MediaItem item;
  final bool busy;
  final VoidCallback onAddRandom;
  final VoidCallback onToggleFavorite;
  final VoidCallback onHide;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAction(
          buttonKey: const Key('batch-favorite'),
          icon: item.favorite
              ? Icons.favorite_rounded
              : Icons.favorite_border_rounded,
          label: 'Keep',
          semanticLabel: item.favorite
              ? 'Remove from favorites'
              : 'Add to favorites',
          onTap: onToggleFavorite,
          active: item.favorite,
        ),
        const SizedBox(height: 14),
        CircleAction(
          buttonKey: const Key('batch-hide'),
          icon: Icons.visibility_off_outlined,
          label: 'Cut',
          semanticLabel: 'Hide this item',
          onTap: onHide,
        ),
        const SizedBox(height: 14),
        CircleAction(
          buttonKey: const Key('batch-add-random'),
          icon: Icons.shuffle_rounded,
          label: 'Add 1',
          semanticLabel: 'Add a random item',
          onTap: busy ? null : onAddRandom,
        ),
        const SizedBox(height: 14),
        CircleAction(
          buttonKey: const Key('batch-remove'),
          icon: Icons.remove_circle_outline,
          label: 'Remove',
          semanticLabel: "Remove from today's batch",
          onTap: busy ? null : onRemove,
          destructive: true,
        ),
      ],
    );
  }
}

class _BatchCaption extends StatelessWidget {
  const _BatchCaption({
    required this.item,
    required this.positionLabel,
    required this.progress,
    required this.onNewSet,
    required this.onNext,
  });

  final MediaItem item;
  final String positionLabel;
  final ValueListenable<PlaybackProgress?> progress;
  final VoidCallback onNewSet;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final parts = <String>[item.mediaType.label.toUpperCase()];
    if (item.isVideo && item.durationMs > 0) {
      final minutes = item.duration.inMinutes;
      final seconds = item.duration.inSeconds
          .remainder(60)
          .toString()
          .padLeft(2, '0');
      parts.add('$minutes:$seconds');
    }
    parts.add('TAKE $positionLabel');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          parts.join('  ·  '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.9,
            color: AppColors.textSecondary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          item.displayName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.displaySmall?.copyWith(
            fontSize: 30,
            height: 1.08,
          ),
        ),
        if (item.albumPath.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            'Album: ${item.albumPath}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 16),
        PlaybackScrubber(progress: progress),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                key: const Key('batch-feed-new-set'),
                onPressed: onNewSet,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('New set'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: onNext,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Next take'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
