import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'core/app_info.dart';
import 'core/clock.dart';
import 'data/batch/batch_repository.dart';
import 'data/db/app_database.dart';
import 'data/media/media_indexer.dart';
import 'data/media/media_repository.dart';
import 'data/media/media_source.dart';
import 'data/media/photo_manager_source.dart';
import 'data/settings/settings_store.dart';
import 'data/watch/watch_repository.dart';
import 'features/feed/feed_controller.dart';
import 'features/feed/feed_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'theme/app_theme.dart';
import 'widgets/exit_guard.dart';
import 'widgets/local_reels_ui.dart';

class LocalReelsApp extends StatefulWidget {
  const LocalReelsApp({
    super.key,
    this.clock = const SystemClock(),
    this.photoSource,
    this.database,
  });

  final Clock clock;
  final PhotoManagerSource? photoSource;
  final AppDatabase? database;

  @override
  State<LocalReelsApp> createState() => _LocalReelsAppState();
}

class _LocalReelsAppState extends State<LocalReelsApp>
    with WidgetsBindingObserver {
  late final PhotoManagerSource _photoSource;

  AppDatabase? _db;
  bool _ownsDatabase = false;
  SettingsStore? _settings;
  MediaRepository? _mediaRepository;
  WatchRepository? _watchRepository;
  BatchRepository? _batchRepository;
  FeedController? _feedController;
  Future<void>? _feedCreation;

  MediaSource? _source;
  bool _bootstrapping = true;
  bool _permissionDenied = false;
  bool _indexing = false;
  int _indexed = 0;
  int _total = 0;
  String? _indexingError;
  String? _fatalError;
  int _sourceEpoch = 0;
  int _permissionCheckVersion = 0;
  MediaSource? _queuedRescan;
  Future<void>? _rescanLoop;

  @override
  void initState() {
    super.initState();
    _photoSource = widget.photoSource ?? PhotoManagerSource();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_bootstrap());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_verifyPermissionOnResume());
    }
  }

  Future<void> _verifyPermissionOnResume() async {
    final source = _source;
    if (_bootstrapping ||
        _fatalError != null ||
        source == null ||
        !source.isConfigured) {
      return;
    }
    final epoch = _sourceEpoch;
    final version = ++_permissionCheckVersion;
    try {
      final permission = await _photoSource.currentPermission();
      if (!mounted ||
          version != _permissionCheckVersion ||
          epoch != _sourceEpoch) {
        return;
      }
      final current = _source;
      if (current == null ||
          current.platformId != source.platformId ||
          current.kind != source.kind) {
        return;
      }
      if (permission == PermissionScope.denied) {
        if (!_permissionDenied) {
          setState(() => _permissionDenied = true);
        }
        return;
      }
      final updated = current.copyWith(permissionScope: permission);
      setState(() {
        _source = updated;
        _permissionDenied = false;
      });
      await _settings?.saveSource(updated);
      if (!mounted ||
          version != _permissionCheckVersion ||
          epoch != _sourceEpoch) {
        return;
      }
      unawaited(_reindex(updated));
      await _createFeed(updated);
    } catch (_) {
      // Keep the current screen when a non-prompting permission check fails.
    }
  }

  Future<void> _bootstrap() async {
    try {
      var db = _db;
      if (db == null) {
        final injected = widget.database;
        if (injected != null) {
          db = injected;
        } else {
          db = await AppDatabase.open();
          _ownsDatabase = true;
        }
      }
      _db = db;
      final settings = _settings ?? SettingsStore(db, clock: widget.clock);
      final mediaRepository = _mediaRepository ?? MediaRepository(db);
      final watchRepository = _watchRepository ?? WatchRepository(db);
      final batchRepository = _batchRepository ?? BatchRepository(db);
      _settings = settings;
      _mediaRepository = mediaRepository;
      _watchRepository = watchRepository;
      _batchRepository = batchRepository;

      final source = _source ?? await settings.loadSource();
      if (!mounted) {
        return;
      }
      setState(() {
        _bootstrapping = false;
        if (source != null && source.isConfigured) {
          _source = source;
        }
      });
      if (source == null || !source.isConfigured) {
        return;
      }

      final permission = await _photoSource.currentPermission();
      if (!mounted) {
        return;
      }
      if (permission == PermissionScope.denied) {
        setState(() {
          _source = source;
          _permissionDenied = true;
        });
        return;
      }

      final updated = source.copyWith(permissionScope: permission);
      setState(() {
        _source = updated;
        _permissionDenied = false;
      });
      unawaited(_reindex(updated));
      await _createFeed(updated);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _bootstrapping = false;
        _fatalError = error.toString();
      });
    }
  }

  Future<void> _createFeed(MediaSource source) {
    if (_feedController != null) {
      return Future<void>.value();
    }
    final inFlight = _feedCreation;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _doCreateFeed(source);
    _feedCreation = future;
    return future.whenComplete(() {
      _feedCreation = null;
    });
  }

  Future<void> _doCreateFeed(MediaSource source) async {
    final settings = _settings;
    final mediaRepository = _mediaRepository;
    final watchRepository = _watchRepository;
    if (settings == null ||
        mediaRepository == null ||
        watchRepository == null) {
      return;
    }
    final order = await settings.loadOrder();
    final muted = await settings.loadMuted();
    final filter = await settings.loadFilter();
    final controller = FeedController(
      source: source,
      mediaRepository: mediaRepository,
      watchRepository: watchRepository,
      settings: settings,
      order: order,
      muted: muted,
      filter: filter,
    );
    await controller.load();
    if (!mounted ||
        _source?.platformId != source.platformId ||
        _source?.kind != source.kind) {
      controller.dispose();
      return;
    }
    setState(() => _feedController = controller);
  }

  Future<void> _onSourceSelected(MediaSource source) async {
    final settings = _settings;
    if (settings == null) {
      return;
    }
    _sourceEpoch++;
    setState(() {
      _source = source;
      _permissionDenied = false;
      _indexing = false;
      _indexed = 0;
      _total = 0;
      _indexingError = null;
    });
    await settings.saveSource(source);
    if (!mounted) {
      return;
    }
    unawaited(_reindex(source));
  }

  Future<void> _reindex(MediaSource source) {
    _queuedRescan = source;
    return _rescanLoop ??= _drainRescans();
  }

  Future<void> _drainRescans() async {
    try {
      while (_queuedRescan != null) {
        final next = _queuedRescan!;
        _queuedRescan = null;
        await _reindexOnce(next);
      }
    } finally {
      _rescanLoop = null;
      final pending = _queuedRescan;
      if (pending != null && mounted) {
        unawaited(_reindex(pending));
      }
    }
  }

  Future<void> _reindexOnce(MediaSource source) async {
    final mediaRepository = _mediaRepository;
    final settings = _settings;
    if (mediaRepository == null || settings == null || !mounted) {
      return;
    }
    final epoch = _sourceEpoch;
    setState(() {
      _indexing = true;
      _indexed = 0;
      _total = 0;
      _indexingError = null;
    });

    final indexer = MediaIndexer(
      source: _photoSource,
      repository: mediaRepository,
      clock: widget.clock,
    );

    try {
      final updated = await indexer.index(
        source,
        onProgress: (done, total) {
          if (!mounted || epoch != _sourceEpoch) {
            return;
          }
          setState(() {
            _indexed = done;
            _total = total;
          });
        },
        onFirstBatch: () {
          if (!mounted || epoch != _sourceEpoch) {
            return;
          }
          unawaited(_createFeed(source));
        },
      );
      if (!mounted || epoch != _sourceEpoch) {
        return;
      }
      await settings.saveSource(updated);
      if (!mounted || epoch != _sourceEpoch) {
        return;
      }
      setState(() {
        _source = updated;
        _indexing = false;
      });
      await _createFeed(updated);
      if (!mounted || epoch != _sourceEpoch) {
        return;
      }
      final controller = _feedController;
      if (controller != null) {
        await controller.load(preserveCurrent: true, pruneFilters: true);
      }
    } catch (error) {
      if (!mounted || epoch != _sourceEpoch) {
        return;
      }
      setState(() {
        _indexing = false;
        _indexingError = error.toString();
      });
      await _createFeed(source);
    }
  }

  Future<void> _onPermissionGranted(PermissionScope scope) async {
    final source = _source;
    if (source == null) {
      return;
    }
    final updated = source.copyWith(permissionScope: scope);
    setState(() {
      _source = updated;
      _permissionDenied = false;
    });
    await _settings?.saveSource(updated);
    if (!mounted) {
      return;
    }
    unawaited(_reindex(updated));
    await _createFeed(updated);
  }

  Future<void> _changeSource() async {
    final settings = _settings;
    if (settings != null) {
      await settings.clearSource();
    }
    _sourceEpoch++;
    _queuedRescan = null;
    final oldController = _feedController;
    if (!mounted) {
      oldController?.dispose();
      return;
    }
    setState(() {
      _feedController = null;
      _source = null;
      _permissionDenied = false;
      _indexing = false;
      _indexed = 0;
      _total = 0;
      _indexingError = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldController?.dispose();
    });
  }

  void _retryBootstrap() {
    setState(() {
      _fatalError = null;
      _bootstrapping = true;
    });
    unawaited(_bootstrap());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppInfo.name,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: ExitGuard(child: _buildHome()),
    );
  }

  Widget _buildHome() {
    if (_bootstrapping) {
      return const _SplashScreen();
    }
    if (_fatalError != null) {
      return _FatalScreen(message: _fatalError!, onRetry: _retryBootstrap);
    }
    final source = _source;
    if (source == null) {
      return OnboardingScreen(
        photoSource: _photoSource,
        onSourceSelected: (selected) => unawaited(_onSourceSelected(selected)),
      );
    }
    if (_permissionDenied) {
      return PermissionGateScreen(
        source: source,
        photoSource: _photoSource,
        onGranted: (scope) => unawaited(_onPermissionGranted(scope)),
        onChangeSource: () => unawaited(_changeSource()),
      );
    }
    final controller = _feedController;
    if (controller == null) {
      return _IndexingScreen(
        source: source,
        indexed: _indexed,
        total: _total,
        error: _indexingError,
        onRetry: () => unawaited(_reindex(source)),
        onChangeSource: () => unawaited(_changeSource()),
      );
    }
    return FeedScreen(
      controller: controller,
      mediaRepository: _mediaRepository!,
      watchRepository: _watchRepository!,
      batchRepository: _batchRepository!,
      photoSource: _photoSource,
      onChangeSource: () => unawaited(_changeSource()),
      onRescan: () => _reindex(source),
      indexing: _indexing,
      indexed: _indexed,
      total: _total,
      indexingError: _indexingError,
      clock: widget.clock,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _queuedRescan = null;
    _feedController?.dispose();
    if (_ownsDatabase) {
      unawaited(_db?.close() ?? Future<void>.value());
    }
    super.dispose();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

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
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LocalReelsWordmark(),
                const SizedBox(height: 22),
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.gold,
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

class _FatalScreen extends StatelessWidget {
  const _FatalScreen({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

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
            child: StatusPanel(
              icon: Icons.storage_outlined,
              title: 'The local library could not be opened',
              body: '$message\n\nYour existing history has not been deleted.',
              actions: [
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IndexingScreen extends StatelessWidget {
  const _IndexingScreen({
    required this.source,
    required this.indexed,
    required this.total,
    required this.error,
    required this.onRetry,
    required this.onChangeSource,
  });

  final MediaSource source;
  final int indexed;
  final int total;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onChangeSource;

  @override
  Widget build(BuildContext context) {
    final progress = total > 0 ? (indexed / total).clamp(0.0, 1.0) : null;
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
            child: StatusPanel(
              icon: Icons.photo_library_outlined,
              title: error == null
                  ? 'Indexing your library'
                  : 'Indexing paused',
              body: error == null
                  ? 'Reading "${source.displayName}" on this device. The feed opens as soon as the first items are ready.'
                  : error!,
              showProgress: true,
              progressValue: progress,
              iconColor: error == null ? AppColors.gold : AppColors.rose,
              actions: [
                if (error != null) ...[
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextButton(
                  onPressed: onChangeSource,
                  child: const Text('Choose another source'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
