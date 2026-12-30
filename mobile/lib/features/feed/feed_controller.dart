import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/folder_paths.dart';
import '../../data/media/feed_filter.dart';
import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/media/media_source.dart';
import '../../data/settings/settings_store.dart';
import '../../data/watch/watch_event.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/discovery/selection.dart';

/// Owns the current round, the active item, and the user's feed preferences.
class FeedController extends ChangeNotifier {
  FeedController({
    required this.source,
    required this.mediaRepository,
    required this.watchRepository,
    required this.settings,
    required FeedOrder order,
    required bool muted,
    FeedFilter filter = FeedFilter.none,
    Random? random,
  }) : _order = order,
       _muted = muted,
       _filter = filter,
       _random = random ?? Random.secure();

  final MediaSource source;
  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final SettingsStore settings;
  final Random _random;

  List<MediaItem> _items = const [];
  int _index = 0;
  FeedOrder _order;
  bool _muted;
  FeedFilter _filter;
  List<MediaItem> _eligible = const [];
  Map<String, int> _folderCounts = const {};
  bool _filteredEmpty = false;
  bool _loading = true;
  String? _error;
  int _roundId = 0;
  String? _lastShownId;
  bool _disposed = false;

  List<MediaItem> get items => List.unmodifiable(_items);
  int get index => _index;
  MediaItem? get current =>
      (_items.isEmpty || _index < 0 || _index >= _items.length)
      ? null
      : _items[_index];
  FeedOrder get order => _order;
  bool get muted => _muted;
  FeedFilter get filter => _filter;
  bool get filterActive => _filter.isActive;
  bool get filteredEmpty => _filteredEmpty;
  bool get loading => _loading;
  String? get error => _error;
  int get roundId => _roundId;
  bool get isEmpty => _items.isEmpty;
  int get eligibleCount => _eligible.length;

  /// Eligible folders, sorted by name with the root folder last.
  List<FolderOption> get folderOptions {
    final entries = _folderCounts.entries.toList()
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

  Future<void> load({
    bool preserveCurrent = false,
    bool pruneFilters = false,
  }) async {
    _loading = true;
    _error = null;
    _safeNotify();
    try {
      final eligible = await mediaRepository.eligible(source.platformId);
      _eligible = eligible;
      _folderCounts = _countFolders(eligible);

      if (eligible.isEmpty) {
        _filteredEmpty = false;
        _items = const [];
        _index = 0;
        _loading = false;
        _safeNotify();
        return;
      }

      if (pruneFilters) {
        await _pruneFilter(eligible);
      }

      final matching = eligible.where(_filter.matches).toList();
      _filteredEmpty = matching.isEmpty;
      if (matching.isEmpty) {
        _items = const [];
        _index = 0;
        _loading = false;
        _safeNotify();
        return;
      }

      final stats = await watchRepository.statsByAsset();
      final selectionItems = matching.map((item) {
        final itemStats = stats[item.assetId] ?? WatchStats.zero;
        return SelectionItem(
          assetId: item.assetId,
          views: itemStats.views,
          watchedMs: itemStats.watchedMs,
        );
      }).toList();

      final currentId = preserveCurrent ? current?.assetId : null;
      final ids = buildRound(
        items: selectionItems,
        order: _order,
        random: _random,
        lastShownId: preserveCurrent ? null : _lastShownId,
      );
      final byId = {for (final item in matching) item.assetId: item};
      final ordered = ids
          .map((id) => byId[id])
          .whereType<MediaItem>()
          .toList(growable: true);

      if (currentId != null) {
        final currentIndex = ordered.indexWhere(
          (item) => item.assetId == currentId,
        );
        if (currentIndex > 0) {
          final item = ordered.removeAt(currentIndex);
          ordered.insert(0, item);
        }
      }

      _items = ordered;
      _index = 0;
      _lastShownId = _items.isEmpty ? null : _items.first.assetId;
      _roundId++;
      _loading = false;
      _safeNotify();
    } catch (error) {
      _error = error.toString();
      _loading = false;
      _safeNotify();
    }
  }

  Map<String, int> _countFolders(List<MediaItem> items) {
    final counts = <String, int>{};
    for (final item in items) {
      final folder = folderOf(item.albumPath);
      counts[folder] = (counts[folder] ?? 0) + 1;
    }
    return counts;
  }

  /// Drops saved folders that no longer exist in the eligible set.
  ///
  /// Only call this after a complete index run. Loading a partial first batch
  /// must not prune saved folders that simply have not been scanned yet.
  Future<void> _pruneFilter(List<MediaItem> eligible) async {
    if (_filter.folders.isEmpty) {
      return;
    }
    final available = _countFolders(eligible).keys.toSet();
    final pruned = _filter.folders.where(available.contains).toSet();
    if (pruned.length == _filter.folders.length) {
      return;
    }
    _filter = _filter.copyWith(folders: pruned);
    await settings.saveFilter(_filter);
  }

  /// Advances one page. At the end of a round, builds a new one without making
  /// the item just shown the first item again (unless it is the only item).
  Future<void> advance() async {
    if (_items.isEmpty) {
      return;
    }
    if (_index < _items.length - 1) {
      _index++;
      _lastShownId = _items[_index].assetId;
      _safeNotify();
      return;
    }
    _lastShownId = _items[_index].assetId;
    await load();
  }

  void setIndex(int value) {
    if (_items.isEmpty || value < 0 || value >= _items.length) {
      return;
    }
    if (_index == value) {
      return;
    }
    _index = value;
    _lastShownId = _items[_index].assetId;
    _safeNotify();
  }

  Future<void> toggleFavorite() async {
    final item = current;
    if (item == null) {
      return;
    }
    final next = !item.favorite;
    _items = [
      for (final entry in _items)
        entry.assetId == item.assetId ? entry.copyWith(favorite: next) : entry,
    ];
    _safeNotify();
    await mediaRepository.setFavorite(item.assetId, next);
    if (!_filter.favoritesOnly || next) {
      return;
    }
    _items = _items
        .where((entry) => entry.assetId != item.assetId)
        .toList(growable: false);
    if (_items.isEmpty) {
      await load();
      return;
    }
    if (_index >= _items.length) {
      _index = _items.length - 1;
    }
    _lastShownId = current?.assetId ?? _lastShownId;
    _safeNotify();
  }

  Future<void> toggleFolder(String folder) async {
    final next = Set<String>.from(_filter.folders);
    if (!next.remove(folder)) {
      next.add(folder);
    }
    await _applyFilter(_filter.copyWith(folders: next));
  }

  Future<void> setFavoritesOnly(bool value) async {
    if (_filter.favoritesOnly == value) {
      return;
    }
    await _applyFilter(_filter.copyWith(favoritesOnly: value));
  }

  Future<void> clearFilters() async {
    if (!_filter.isActive) {
      return;
    }
    await _applyFilter(FeedFilter.none);
  }

  Future<void> _applyFilter(FeedFilter next) async {
    _filter = next;
    _safeNotify();
    await settings.saveFilter(next);
    await load(preserveCurrent: true);
  }

  Future<void> hideActive() async {
    final item = current;
    if (item == null) {
      return;
    }
    await mediaRepository.setHidden(item.assetId, true);
    _items = _items
        .where((entry) => entry.assetId != item.assetId)
        .toList(growable: false);
    if (_items.isEmpty) {
      _index = 0;
    } else if (_index >= _items.length) {
      _index = _items.length - 1;
    }
    _lastShownId = current?.assetId ?? _lastShownId;
    _safeNotify();
  }

  Future<void> markBrokenAndSkip([String? assetId]) async {
    final item = _itemFor(assetId);
    if (item == null) {
      return;
    }
    await mediaRepository.markBroken(item.assetId, 'Could not load media');
    final removedIndex = _items.indexWhere(
      (entry) => entry.assetId == item.assetId,
    );
    _items = _items
        .where((entry) => entry.assetId != item.assetId)
        .toList(growable: false);
    if (_items.isEmpty) {
      _index = 0;
    } else if (removedIndex >= 0 && removedIndex < _index) {
      _index--;
    } else if (_index >= _items.length) {
      _index = _items.length - 1;
    }
    _lastShownId = current?.assetId ?? _lastShownId;
    _safeNotify();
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

  Future<void> toggleMute() async {
    _muted = !_muted;
    _safeNotify();
    await settings.saveMuted(_muted);
  }

  Future<void> setOrder(FeedOrder order) async {
    if (_order == order) {
      return;
    }
    _order = order;
    _safeNotify();
    await settings.saveOrder(order);
    await load(preserveCurrent: true);
  }

  Future<void> restoreHidden(String assetId) async {
    await mediaRepository.setHidden(assetId, false);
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
