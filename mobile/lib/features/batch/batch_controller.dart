import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/clock.dart';
import '../../core/dates.dart';
import '../../core/folder_paths.dart';
import '../../data/batch/batch_repository.dart';
import '../../data/batch/daily_batch.dart';
import '../../data/media/feed_filter.dart';
import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/media_source.dart';
import '../../data/settings/settings_store.dart';
import '../../services/batch/batch_selection.dart';

enum BatchPhase { loading, setup, choice, feed, empty, error }

/// Owns the daily batch lifecycle: setup, previous choice, shuffled passes, and
/// per-item actions.
///
/// Stored IDs remain the authoritative set and are never reordered on disk.
/// Each pass is an ephemeral shuffled permutation of the visible set; passes
/// continue indefinitely, like the web batch.
class BatchController extends ChangeNotifier {
  BatchController({
    required this.source,
    required this.mediaRepository,
    required this.batchRepository,
    required this.settings,
    required this.clock,
    Random? random,
  }) : _random = random ?? Random.secure();

  final MediaSource source;
  final MediaRepository mediaRepository;
  final BatchRepository batchRepository;
  final SettingsStore settings;
  final Clock clock;
  final Random _random;

  BatchPhase _phase = BatchPhase.loading;
  BatchPhase? _setupReturnPhase;
  DailyBatch? _batch;
  DailyBatch? _previous;
  List<MediaItem> _eligible = const [];
  List<MediaItem> _pool = const [];
  List<MediaItem> _items = const [];
  int _index = 0;
  int _defaultSize = 10;
  String? _defaultFolder;
  String _today = '';
  bool _muted = true;
  String? _error;
  String? _actionError;
  bool _busy = false;
  int _loadVersion = 0;
  bool _disposed = false;

  BatchPhase get phase => _phase;
  DailyBatch? get batch => _batch;
  DailyBatch? get previous => _previous;
  List<MediaItem> get items => List.unmodifiable(_items);
  int get index => _index;
  MediaItem? get current =>
      (_items.isEmpty || _index < 0 || _index >= _items.length)
      ? null
      : _items[_index];
  int get defaultSize => _defaultSize;
  String? get defaultFolder => _defaultFolder;
  String get today => _today;
  bool get muted => _muted;
  String? get error => _error;
  String? get actionError => _actionError;
  bool get busy => _busy;
  bool get isEmpty => _items.isEmpty;
  bool get hasLoaded => _today.isNotEmpty;
  bool get canCancelSetup =>
      _phase == BatchPhase.setup && _setupReturnPhase != null;

  String get scopeLabel {
    final folder = _batch?.folder;
    if (folder == null || folder.isEmpty) {
      return 'All folders';
    }
    return folder == rootFolder ? 'Root folder' : folder;
  }

  String get positionLabel {
    if (_items.isEmpty) {
      return '0/0';
    }
    return '${_index + 1}/${_items.length}';
  }

  /// Eligible folders, sorted by name with the root folder last.
  List<FolderOption> get folderOptions {
    final counts = <String, int>{};
    for (final item in _eligible) {
      final folder = folderOf(item.albumPath);
      counts[folder] = (counts[folder] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) {
        if (a.key == rootFolder || b.key == rootFolder) {
          if (a.key == b.key) {
            return 0;
          }
          return a.key == rootFolder ? 1 : -1;
        }
        final byName = a.key.toLowerCase().compareTo(b.key.toLowerCase());
        return byName != 0 ? byName : a.key.compareTo(b.key);
      });
    return [
      for (final entry in entries)
        FolderOption(name: entry.key, count: entry.value),
    ];
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    _phase = BatchPhase.loading;
    _error = null;
    _actionError = null;
    _busy = false;
    _setupReturnPhase = null;
    _batch = null;
    _previous = null;
    _pool = const [];
    _items = const [];
    _index = 0;
    _safeNotify();
    try {
      final defaultSize = await settings.loadBatchSize();
      final defaultFolder = await settings.loadBatchFolder();
      final muted = await settings.loadMuted();
      final today = localDateKey(clock.now());
      final eligible = await mediaRepository.eligible(source.platformId);
      if (!_isCurrentLoad(version)) {
        return;
      }
      final todayBatch = await batchRepository.forDate(today);
      if (!_isCurrentLoad(version)) {
        return;
      }
      DailyBatch? previous;
      if (todayBatch == null) {
        previous = await batchRepository.previousBefore(today);
        if (!_isCurrentLoad(version)) {
          return;
        }
      }
      _defaultSize = defaultSize;
      _defaultFolder = defaultFolder;
      _muted = muted;
      _today = today;
      _eligible = eligible;
      if (todayBatch != null) {
        _batch = todayBatch;
        _previous = null;
        _hydrate(todayBatch);
        _phase = _items.isEmpty ? BatchPhase.empty : BatchPhase.feed;
      } else {
        _batch = null;
        _previous = previous;
        _phase = previous == null ? BatchPhase.setup : BatchPhase.choice;
      }
      _safeNotify();
    } catch (error) {
      if (!_isCurrentLoad(version)) {
        return;
      }
      _error = error.toString();
      _phase = BatchPhase.error;
      _safeNotify();
    }
  }

  bool _isCurrentLoad(int version) => !_disposed && version == _loadVersion;

  /// Reloads today's batch when the local calendar date has advanced.
  Future<void> checkDayRollover() async {
    if (_busy || _today.isEmpty) {
      return;
    }
    final today = localDateKey(clock.now());
    if (today == _today) {
      return;
    }
    await load();
  }

  Future<void> createNew(int size, String? folder) async {
    if (_busy || _today.isEmpty) {
      return;
    }
    if (size < 1 || size > 500) {
      _actionError = 'Choose a batch size between 1 and 500.';
      _safeNotify();
      return;
    }
    final normalizedFolder = _normalizeFolder(folder);
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      final eligible = await mediaRepository.eligible(source.platformId);
      _eligible = eligible;
      final scope = _scopeFor(eligible, normalizedFolder);
      if (scope.isEmpty) {
        _actionError = 'No media is available in this scope.';
        return;
      }
      final ids = pickBatchIds(
        pool: [for (final item in scope) item.assetId],
        size: size,
        random: _random,
      );
      final saved = await batchRepository.save(
        date: _today,
        size: size,
        folder: normalizedFolder,
        assetIds: ids,
        createdAt: clock.nowMs(),
      );
      await settings.saveBatchSetup(size: size, folder: normalizedFolder);
      _defaultSize = size;
      _defaultFolder = normalizedFolder;
      _batch = saved;
      _previous = null;
      _setupReturnPhase = null;
      _hydrate(saved, eligible: eligible);
      _phase = _items.isEmpty ? BatchPhase.empty : BatchPhase.feed;
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> continueLast() async {
    final previous = _previous;
    if (_busy || previous == null || _today.isEmpty) {
      return;
    }
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      final eligible = await mediaRepository.eligible(source.platformId);
      _eligible = eligible;
      final saved = await batchRepository.save(
        date: _today,
        size: previous.size,
        folder: previous.folder,
        assetIds: previous.assetIds,
        createdAt: clock.nowMs(),
      );
      _batch = saved;
      _previous = null;
      _setupReturnPhase = null;
      _hydrate(saved, eligible: eligible);
      _phase = _items.isEmpty ? BatchPhase.empty : BatchPhase.feed;
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  void openSetup() {
    if (_phase == BatchPhase.setup) {
      return;
    }
    _setupReturnPhase = _phase;
    _actionError = null;
    _phase = BatchPhase.setup;
    _safeNotify();
  }

  void cancelSetup() {
    if (!canCancelSetup) {
      return;
    }
    final previousPhase = _setupReturnPhase;
    _setupReturnPhase = null;
    _actionError = null;
    switch (previousPhase) {
      case BatchPhase.feed:
        _phase = _items.isEmpty ? BatchPhase.empty : BatchPhase.feed;
      case BatchPhase.empty:
        _phase = BatchPhase.empty;
      case BatchPhase.choice:
        _phase = _previous == null ? BatchPhase.setup : BatchPhase.choice;
      case _:
        _phase = _items.isEmpty ? BatchPhase.empty : BatchPhase.feed;
    }
    _safeNotify();
  }

  void advance() {
    if (_items.isEmpty) {
      return;
    }
    if (_index < _items.length - 1) {
      _index++;
      _safeNotify();
      return;
    }
    _startPass(lastShownId: _items[_index].assetId);
    _safeNotify();
  }

  void setIndex(int value) {
    if (_items.isEmpty || value < 0 || value >= _items.length) {
      return;
    }
    if (_index == value) {
      return;
    }
    _index = value;
    _safeNotify();
  }

  Future<void> addRandom() async {
    final batch = _batch;
    if (_busy || batch == null) {
      return;
    }
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      final eligible = await mediaRepository.eligible(source.platformId);
      _eligible = eligible;
      final scope = _scopeFor(eligible, batch.folder);
      final id = pickAdditionalId(
        pool: [for (final item in scope) item.assetId],
        exclude: batch.assetIds.toSet(),
        random: _random,
      );
      if (id == null) {
        _actionError = 'No unused media is left in this scope.';
        return;
      }
      final item = scope.firstWhere((entry) => entry.assetId == id);
      final saved = await batchRepository.save(
        date: batch.date,
        size: batch.size,
        folder: batch.folder,
        assetIds: [...batch.assetIds, id],
        createdAt: batch.createdAt,
      );
      _batch = saved;
      _pool = [..._pool, item];
      if (_items.isEmpty) {
        _startPass();
        _phase = BatchPhase.feed;
      } else {
        final insertAt = (_index + 1).clamp(0, _items.length);
        final updated = [..._items];
        updated.insert(insertAt, item);
        _items = updated;
      }
      _phase = BatchPhase.feed;
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> removeActive() async {
    final batch = _batch;
    final item = current;
    if (_busy || batch == null || item == null) {
      return;
    }
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      final ids = [...batch.assetIds]..remove(item.assetId);
      final saved = await batchRepository.save(
        date: batch.date,
        size: batch.size,
        folder: batch.folder,
        assetIds: ids,
        createdAt: batch.createdAt,
      );
      _batch = saved;
      _removeVisible(item.assetId, fromEligible: false);
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> toggleFavorite() async {
    final item = current;
    if (_busy || item == null) {
      return;
    }
    final previousFavorite = item.favorite;
    final next = !previousFavorite;
    _busy = true;
    _actionError = null;
    _replaceItem(item, (entry) => entry.copyWith(favorite: next));
    _safeNotify();
    try {
      await mediaRepository.setFavorite(item.assetId, next);
    } catch (error) {
      _replaceItem(item, (entry) => entry.copyWith(favorite: previousFavorite));
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> toggleMute() async {
    _muted = !_muted;
    _safeNotify();
    await settings.saveMuted(_muted);
  }

  Future<void> hideActive() async {
    final item = current;
    if (_busy || item == null) {
      return;
    }
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      await mediaRepository.setHidden(item.assetId, true);
      _removeVisible(item.assetId);
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<void> markBrokenAndSkip([String? assetId]) async {
    final item = _itemFor(assetId);
    if (_busy || item == null) {
      return;
    }
    _busy = true;
    _actionError = null;
    _safeNotify();
    try {
      await mediaRepository.markBroken(item.assetId, 'Could not load media');
      _removeVisible(item.assetId);
    } catch (error) {
      _actionError = error.toString();
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  MediaItem? _itemFor(String? assetId) {
    if (assetId == null) {
      return current;
    }
    for (final item in _items) {
      if (item.assetId == assetId) {
        return item;
      }
    }
    return null;
  }

  void clearActionError() {
    if (_actionError == null) {
      return;
    }
    _actionError = null;
    _safeNotify();
  }

  void _hydrate(DailyBatch batch, {List<MediaItem>? eligible}) {
    final sourceItems = eligible ?? _eligible;
    final byId = {for (final item in sourceItems) item.assetId: item};
    final seen = <String>{};
    final pool = <MediaItem>[];
    for (final id in batch.assetIds) {
      final item = byId[id];
      if (item == null || !seen.add(id)) {
        continue;
      }
      if (!_inScope(item, batch.folder)) {
        continue;
      }
      pool.add(item);
    }
    _pool = List.unmodifiable(pool);
    _startPass();
  }

  /// Builds a fresh shuffled pass over [pool]. The previous pass's final item
  /// is moved away from the front when possible, matching the web batch.
  void _startPass({String? lastShownId}) {
    final next = List<MediaItem>.of(_pool);
    next.shuffle(_random);
    if (next.length > 1 &&
        lastShownId != null &&
        next.first.assetId == lastShownId) {
      final swap = next.indexWhere((item) => item.assetId != lastShownId);
      if (swap > 0) {
        final first = next[0];
        next[0] = next[swap];
        next[swap] = first;
      }
    }
    _items = List.unmodifiable(next);
    _index = 0;
  }

  void _removeVisible(String assetId, {bool fromEligible = true}) {
    final previousLength = _items.length;
    _pool = _pool.where((item) => item.assetId != assetId).toList();
    _items = _items.where((item) => item.assetId != assetId).toList();
    if (fromEligible) {
      _eligible = _eligible.where((item) => item.assetId != assetId).toList();
    }
    if (_items.isEmpty) {
      _index = 0;
      _phase = BatchPhase.empty;
    } else if (_index >= _items.length) {
      _index = _items.length - 1;
    } else if (_index > 0 && previousLength > _items.length) {
      _index = _index.clamp(0, _items.length - 1);
    }
  }

  void _replaceItem(MediaItem item, MediaItem Function(MediaItem) update) {
    _items = [
      for (final entry in _items)
        entry.assetId == item.assetId ? update(entry) : entry,
    ];
    _pool = [
      for (final entry in _pool)
        entry.assetId == item.assetId ? update(entry) : entry,
    ];
    _eligible = [
      for (final entry in _eligible)
        entry.assetId == item.assetId ? update(entry) : entry,
    ];
  }

  List<MediaItem> _scopeFor(List<MediaItem> eligible, String? folder) {
    if (folder == null || folder.isEmpty) {
      return eligible;
    }
    return [
      for (final item in eligible)
        if (matchesFolder(item.albumPath, folder)) item,
    ];
  }

  bool _inScope(MediaItem item, String? folder) {
    return folder == null || folder.isEmpty
        ? true
        : matchesFolder(item.albumPath, folder);
  }

  String? _normalizeFolder(String? folder) {
    final normalized = normalizeAlbumPath(folder ?? '');
    return normalized.isEmpty ? null : normalized;
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
