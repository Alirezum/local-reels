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

class LocalReelsApp extends StatefulWidget {
  const LocalReelsApp({super.key, this.clock = const SystemClock()});

  final Clock clock;

  @override
  State<LocalReelsApp> createState() => _LocalReelsAppState();
}

class _LocalReelsAppState extends State<LocalReelsApp> {
  final PhotoManagerSource _photoSource = PhotoManagerSource();

  AppDatabase? _db;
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

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    try {
      final db = _db ?? await AppDatabase.open();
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

  Future<void> _reindex(MediaSource source) async {
    if (_indexing) {
      return;
    }
    final mediaRepository = _mediaRepository;
    final settings = _settings;
    if (mediaRepository == null || settings == null) {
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
    unawaited(_reindex(updated));
    await _createFeed(updated);
  }

  Future<void> _changeSource() async {
    final settings = _settings;
    if (settings != null) {
      await settings.clearSource();
    }
    _sourceEpoch++;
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
      home: _buildHome(),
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
    if (_permissionDenied && _feedController == null) {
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
    _feedController?.dispose();
    unawaited(_db?.close() ?? Future<void>.value());
    super.dispose();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: const BoxDecoration(
                gradient: accentGradient,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'LOCAL REELS',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(letterSpacing: 2.6, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 22),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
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
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.storage_outlined,
                  size: 44,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: 18),
                Text(
                  'The local library could not be opened',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  '$message\n\nYour existing history has not been deleted.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: onRetry,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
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
                    Icons.photo_library_outlined,
                    size: 30,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  error == null ? 'Indexing your library' : 'Indexing paused',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                Text(
                  error == null
                      ? 'Reading "${source.displayName}" on this device. The feed opens as soon as the first items are ready.'
                      : error!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: error == null
                        ? AppColors.textSecondary
                        : AppColors.danger,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 220,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 3,
                    color: AppColors.pink,
                    backgroundColor: AppColors.chromeStrong,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  total > 0 ? '$indexed of $total items' : 'Looking for media…',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 26),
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
        ),
      ),
    );
  }
}
