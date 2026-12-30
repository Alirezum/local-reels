import 'dart:math' as math;

import '../../core/folder_paths.dart';

/// One Android media-store bucket discovered from `AssetPathEntity`.
class FolderBucket {
  const FolderBucket({
    required this.id,
    required this.path,
    required this.count,
  });

  final String id;
  final String path;
  final int count;
}

/// All buckets beneath one top-level folder.
class FolderGroup {
  const FolderGroup({
    required this.name,
    required this.bucketIds,
    required this.count,
    this.includesSubfolders = false,
  });

  final String name;
  final List<String> bucketIds;
  final int count;

  /// True when at least one aggregated bucket sits below a nested path.
  final bool includesSubfolders;
}

/// Groups flat media-store buckets into top-level folders.
///
/// Android exposes `DCIM/Camera` and `DCIM/Screenshots` as separate albums, but
/// the picker and feed use the web app's top-level folder identity. Counts are
/// the sum of every descendant bucket.
List<FolderGroup> groupFolderBuckets(Iterable<FolderBucket> buckets) {
  final grouped = <String, List<FolderBucket>>{};
  for (final bucket in buckets) {
    if (bucket.count <= 0) {
      continue;
    }
    final name = folderOf(bucket.path);
    (grouped[name] ??= <FolderBucket>[]).add(bucket);
  }
  final groups = <FolderGroup>[
    for (final entry in grouped.entries)
      FolderGroup(
        name: entry.key,
        bucketIds: [for (final bucket in entry.value) bucket.id]..sort(),
        count: entry.value.fold(0, (sum, bucket) => sum + bucket.count),
        includesSubfolders: entry.value.any(
          (bucket) => hasNestedSegments(bucket.path),
        ),
      ),
  ];
  groups.sort((a, b) {
    if (a.name == rootFolder || b.name == rootFolder) {
      if (a.name == b.name) {
        return 0;
      }
      return a.name == rootFolder ? 1 : -1;
    }
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0 ? byName : a.name.compareTo(b.name);
  });
  return groups;
}

/// One slice of a virtual page mapped onto a concrete bucket range.
class BucketPage {
  const BucketPage({
    required this.bucketId,
    required this.start,
    required this.end,
  });

  final String bucketId;
  final int start;
  final int end;
}

/// Maps virtual `page`/`size` offsets across buckets in order.
///
/// The indexer keeps its existing 200-item paging contract while a folder
/// source transparently spans several media-store buckets. Buckets with no
/// items and slices beyond the end are omitted.
List<BucketPage> planBucketPages({
  required List<FolderBucket> buckets,
  required int page,
  required int size,
}) {
  assert(page >= 0, 'page must be non-negative');
  assert(size > 0, 'size must be positive');
  var offset = page * size;
  var remaining = size;
  final slices = <BucketPage>[];
  for (final bucket in buckets) {
    if (bucket.count <= 0) {
      continue;
    }
    if (offset >= bucket.count) {
      offset -= bucket.count;
      continue;
    }
    final start = offset;
    offset = 0;
    final end = math.min(bucket.count, start + remaining);
    slices.add(BucketPage(bucketId: bucket.id, start: start, end: end));
    remaining -= end - start;
    if (remaining <= 0) {
      break;
    }
  }
  return slices;
}
