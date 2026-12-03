import '../../data/watch/watch_event.dart';

/// Derives view sessions from raw watch events.
///
/// A new view starts when the gap between consecutive `recorded_at` values for
/// the same asset is at least 30,000 ms. Continuous 5-second flushes are one
/// view.
WatchStats deriveWatchStats(Iterable<WatchEvent> events) {
  final usable = events.where((event) => event.watchedMs > 0).toList();
  if (usable.isEmpty) {
    return WatchStats.zero;
  }
  usable.sort((a, b) {
    final byTime = a.recordedAt.compareTo(b.recordedAt);
    if (byTime != 0) {
      return byTime;
    }
    return (a.id ?? 0).compareTo(b.id ?? 0);
  });

  var views = 1;
  var watchedMs = usable.first.watchedMs;
  for (var i = 1; i < usable.length; i++) {
    final gap = usable[i].recordedAt - usable[i - 1].recordedAt;
    if (gap >= 30000) {
      views++;
    }
    watchedMs += usable[i].watchedMs;
  }
  return WatchStats(views: views, watchedMs: watchedMs);
}
