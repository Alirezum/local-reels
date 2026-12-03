import 'dart:math';

import 'package:flutter/foundation.dart';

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
    Random? random,
  }) : _order = order,
       _muted = muted,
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
  bool get loading => _loading;
  String? get error => _error;
  int get roundId => _roundId;
  bool get isEmpty => _items.isEmpty;

  Future<void> load({bool preserveCurrent = false}) async {
    _loading = true;
    _error = null;
    _safeNotify();
    try {
      final eligible = await mediaRepository.eligible(source.platformId);
      if (eligible.isEmpty) {
        _items = const [];
        _index = 0;
        _loading = false;
        _safeNotify();
        return;
      }
      final stats = await watchRepository.statsByAsset();
      final selectionItems = eligible.map((item) {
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
      final byId = {for (final item in eligible) item.assetId: item};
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

  Future<void> markBrokenAndSkip() async {
    final item = current;
    if (item == null) {
      return;
    }
    await mediaRepository.markBroken(item.assetId, 'Could not load media');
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
