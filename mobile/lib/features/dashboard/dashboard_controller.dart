import 'package:flutter/foundation.dart';

import '../../core/clock.dart';
import '../../data/media/media_item.dart';
import '../../data/media/media_repository.dart';
import '../../data/watch/watch_repository.dart';
import '../../services/stats/dashboard_stats.dart';

enum DashboardGrouping {
  daily('Daily'),
  weekly('Weekly');

  const DashboardGrouping(this.label);

  final String label;
}

/// Loads and exposes derived dashboard values. Every range change re-aggregates
/// from the stored events; no counter is cached in the database.
class DashboardController extends ChangeNotifier {
  DashboardController({
    required this.mediaRepository,
    required this.watchRepository,
    this.clock = const SystemClock(),
    int rangeDays = 30,
    DashboardGrouping grouping = DashboardGrouping.daily,
  }) : _rangeDays = rangeDays,
       _grouping = grouping;

  static const List<int> ranges = <int>[7, 30, 90];

  final MediaRepository mediaRepository;
  final WatchRepository watchRepository;
  final Clock clock;

  int _rangeDays;
  DashboardGrouping _grouping;
  DashboardStats? _stats;
  bool _loading = false;
  String? _error;
  int _loadVersion = 0;
  bool _disposed = false;

  int get rangeDays => _rangeDays;
  DashboardGrouping get grouping => _grouping;
  DashboardStats? get stats => _stats;
  bool get loading => _loading;
  String? get error => _error;
  bool get hasLoaded => _stats != null;

  List<DailyActivity> get activity {
    final value = _stats;
    if (value == null) {
      return const <DailyActivity>[];
    }
    return _grouping == DashboardGrouping.daily ? value.daily : value.weekly;
  }

  Future<void> load() async {
    final version = ++_loadVersion;
    _loading = true;
    _error = null;
    _safeNotify();
    try {
      final events = await watchRepository.allEvents();
      final items = await mediaRepository.allItems();
      final stats = buildDashboardStats(
        events: events,
        mediaById: <String, MediaItem>{
          for (final item in items) item.assetId: item,
        },
        now: clock.now(),
        rangeDays: _rangeDays,
      );
      if (_disposed || version != _loadVersion) {
        return;
      }
      _stats = stats;
      _loading = false;
      _safeNotify();
    } catch (error) {
      if (_disposed || version != _loadVersion) {
        return;
      }
      _error = error.toString();
      _loading = false;
      _safeNotify();
    }
  }

  Future<void> setRange(int days) async {
    if (!ranges.contains(days) || days == _rangeDays) {
      return;
    }
    _rangeDays = days;
    _safeNotify();
    await load();
  }

  void setGrouping(DashboardGrouping grouping) {
    if (_grouping == grouping) {
      return;
    }
    _grouping = grouping;
    _safeNotify();
  }

  Future<void> refresh() => load();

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
