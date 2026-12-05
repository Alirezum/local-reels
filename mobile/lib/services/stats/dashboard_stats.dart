import '../../core/folder_paths.dart';
import '../../data/media/media_item.dart';
import '../../data/watch/watch_event.dart';

/// All-time totals for the watch dashboard.
class DashboardSummary {
  const DashboardSummary({
    required this.totalWatchedMs,
    required this.totalViews,
    required this.distinctItems,
    required this.averageMsPerView,
  });

  static const empty = DashboardSummary(
    totalWatchedMs: 0,
    totalViews: 0,
    distinctItems: 0,
    averageMsPerView: 0,
  );

  final int totalWatchedMs;
  final int totalViews;
  final int distinctItems;
  final double averageMsPerView;
}

/// One local calendar day or Monday-start week of activity.
class DailyActivity {
  const DailyActivity({
    required this.day,
    required this.watchedMs,
    required this.views,
  });

  final DateTime day;
  final int watchedMs;
  final int views;
}

class TopWatchedItem {
  const TopWatchedItem({
    required this.assetId,
    required this.displayName,
    required this.watchedMs,
    required this.views,
  });

  final String assetId;
  final String displayName;
  final int watchedMs;
  final int views;
}

class FolderActivity {
  const FolderActivity({
    required this.folder,
    required this.watchedMs,
    required this.views,
  });

  final String folder;
  final int watchedMs;
  final int views;
}

class DashboardStats {
  const DashboardStats({
    required this.summary,
    required this.daily,
    required this.weekly,
    required this.top,
    required this.folders,
  });

  static const empty = DashboardStats(
    summary: DashboardSummary.empty,
    daily: <DailyActivity>[],
    weekly: <DailyActivity>[],
    top: <TopWatchedItem>[],
    folders: <FolderActivity>[],
  );

  final DashboardSummary summary;
  final List<DailyActivity> daily;
  final List<DailyActivity> weekly;
  final List<TopWatchedItem> top;
  final List<FolderActivity> folders;

  bool get hasHistory => summary.totalWatchedMs > 0;
}

/// Aggregates append-only watch events into dashboard values.
///
/// This is the mobile counterpart of the backend stats service: view starts use
/// the 30-second session gap, days use the device's local calendar, and weeks
/// start on Monday. Every value is derived; nothing here is persisted.
DashboardStats buildDashboardStats({
  required List<WatchEvent> events,
  required Map<String, MediaItem> mediaById,
  required DateTime now,
  int rangeDays = 7,
  int topLimit = 10,
}) {
  assert(rangeDays > 0, 'rangeDays must be positive');
  assert(topLimit >= 0, 'topLimit cannot be negative');

  final today = _dateOnly(now);
  final startDay = _shiftDays(today, -(rangeDays - 1));
  final days = <DateTime>[
    for (var i = 0; i < rangeDays; i++) _shiftDays(startDay, i),
  ];
  final dayIndex = <String, int>{
    for (var i = 0; i < days.length; i++) _dayKey(days[i]): i,
  };
  final dailyMs = List<int>.filled(rangeDays, 0);
  final dailyViews = List<int>.filled(rangeDays, 0);
  final folderMs = <String, int>{};
  final folderViews = <String, int>{};

  final byAsset = <String, List<WatchEvent>>{};
  for (final event in events) {
    if (event.watchedMs <= 0) {
      continue;
    }
    (byAsset[event.assetId] ??= <WatchEvent>[]).add(event);
  }

  var totalWatchedMs = 0;
  var totalViews = 0;
  final assetTotals = <String, _AssetTotals>{};

  for (final entry in byAsset.entries) {
    final assetEvents = entry.value
      ..sort((a, b) {
        final byTime = a.recordedAt.compareTo(b.recordedAt);
        if (byTime != 0) {
          return byTime;
        }
        return (a.id ?? 0).compareTo(b.id ?? 0);
      });

    final totals = _AssetTotals();
    int? previousRecordedAt;
    for (final event in assetEvents) {
      final isViewStart =
          previousRecordedAt == null ||
          event.recordedAt - previousRecordedAt >= 30000;
      previousRecordedAt = event.recordedAt;

      totals.watchedMs += event.watchedMs;
      if (isViewStart) {
        totals.views++;
      }
      totalWatchedMs += event.watchedMs;

      final eventDay = _dateOnly(
        DateTime.fromMillisecondsSinceEpoch(event.recordedAt),
      );
      final index = dayIndex[_dayKey(eventDay)];
      if (index == null) {
        continue;
      }
      dailyMs[index] += event.watchedMs;
      if (isViewStart) {
        dailyViews[index]++;
      }
      final media = mediaById[event.assetId];
      final folder = media == null ? rootFolder : folderOf(media.albumPath);
      folderMs[folder] = (folderMs[folder] ?? 0) + event.watchedMs;
      if (isViewStart) {
        folderViews[folder] = (folderViews[folder] ?? 0) + 1;
      }
    }
    totalViews += totals.views;
    assetTotals[entry.key] = totals;
  }

  final summary = DashboardSummary(
    totalWatchedMs: totalWatchedMs,
    totalViews: totalViews,
    distinctItems: byAsset.length,
    averageMsPerView: totalViews == 0 ? 0 : totalWatchedMs / totalViews,
  );

  final daily = <DailyActivity>[
    for (var i = 0; i < rangeDays; i++)
      DailyActivity(day: days[i], watchedMs: dailyMs[i], views: dailyViews[i]),
  ];

  final weeklyMs = <String, int>{};
  final weeklyViews = <String, int>{};
  final weeklyDays = <String, DateTime>{};
  for (var i = 0; i < daily.length; i++) {
    final monday = _mondayOf(daily[i].day);
    final key = _dayKey(monday);
    weeklyDays[key] = monday;
    weeklyMs[key] = (weeklyMs[key] ?? 0) + daily[i].watchedMs;
    weeklyViews[key] = (weeklyViews[key] ?? 0) + daily[i].views;
  }
  final weekly = <DailyActivity>[
    for (final key in weeklyDays.keys)
      DailyActivity(
        day: weeklyDays[key]!,
        watchedMs: weeklyMs[key] ?? 0,
        views: weeklyViews[key] ?? 0,
      ),
  ];

  final top =
      <TopWatchedItem>[
        for (final entry in assetTotals.entries)
          TopWatchedItem(
            assetId: entry.key,
            displayName: mediaById[entry.key]?.displayName ?? entry.key,
            watchedMs: entry.value.watchedMs,
            views: entry.value.views,
          ),
      ]..sort((a, b) {
        final byWatch = b.watchedMs.compareTo(a.watchedMs);
        if (byWatch != 0) {
          return byWatch;
        }
        final byName = a.displayName.toLowerCase().compareTo(
          b.displayName.toLowerCase(),
        );
        if (byName != 0) {
          return byName;
        }
        return a.assetId.compareTo(b.assetId);
      });

  final folders =
      <FolderActivity>[
        for (final entry in folderMs.entries)
          FolderActivity(
            folder: entry.key,
            watchedMs: entry.value,
            views: folderViews[entry.key] ?? 0,
          ),
      ]..sort((a, b) {
        final byWatch = b.watchedMs.compareTo(a.watchedMs);
        if (byWatch != 0) {
          return byWatch;
        }
        return a.folder.compareTo(b.folder);
      });

  return DashboardStats(
    summary: summary,
    daily: daily,
    weekly: weekly,
    top: top.take(topLimit).toList(growable: false),
    folders: List.unmodifiable(folders),
  );
}

class _AssetTotals {
  int watchedMs = 0;
  int views = 0;
}

DateTime _dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

DateTime _shiftDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

DateTime _mondayOf(DateTime day) => _shiftDays(day, -(day.weekday - 1));

String _dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
