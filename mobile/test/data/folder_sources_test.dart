import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/data/media/folder_sources.dart';

void main() {
  group('groupFolderBuckets', () {
    test('sums nested buckets into top-level folders', () {
      final groups = groupFolderBuckets(const [
        FolderBucket(id: 'b1', path: 'DCIM/Camera', count: 3),
        FolderBucket(id: 'b2', path: 'DCIM/Screenshots', count: 2),
        FolderBucket(id: 'b3', path: 'Pictures/Screenshots', count: 4),
        FolderBucket(id: 'b4', path: 'DCIM', count: 1),
      ]);

      expect(groups.map((group) => group.name), ['DCIM', 'Pictures']);
      expect(groups.first.count, 6);
      expect(groups.first.bucketIds, ['b1', 'b2', 'b4']);
      expect(groups.first.includesSubfolders, isTrue);
      expect(groups.last.count, 4);
      expect(groups.last.includesSubfolders, isTrue);
    });

    test('flat and root groups do not claim subfolders', () {
      final groups = groupFolderBuckets(const [
        FolderBucket(id: 'flat', path: 'Download', count: 2),
        FolderBucket(id: 'root', path: '', count: 1),
      ]);

      expect(groups.map((group) => group.name), ['Download', '(root)']);
      expect(groups.every((group) => !group.includesSubfolders), isTrue);
    });

    test('normalizes separators and puts root last', () {
      final groups = groupFolderBuckets(const [
        FolderBucket(id: 'root', path: '', count: 1),
        FolderBucket(id: 'win', path: r'Pictures\Screenshots', count: 2),
        FolderBucket(id: 'trail', path: '/DCIM//Camera/', count: 3),
      ]);

      expect(groups.map((group) => group.name), ['DCIM', 'Pictures', '(root)']);
      expect(groups.first.count, 3);
      expect(groups.first.includesSubfolders, isTrue);
      expect(groups.last.count, 1);
      expect(groups.last.includesSubfolders, isFalse);
    });

    test('drops empty buckets and is deterministic', () {
      final groups = groupFolderBuckets(const [
        FolderBucket(id: 'b', path: 'b', count: 1),
        FolderBucket(id: 'a', path: 'A', count: 0),
        FolderBucket(id: 'c', path: 'a', count: 2),
      ]);

      expect(groups, hasLength(2));
      expect(groups.map((group) => group.name), ['a', 'b']);
      expect(groups.first.bucketIds, ['c']);
      expect(groups.every((group) => !group.includesSubfolders), isTrue);
    });
  });

  group('planBucketPages', () {
    const buckets = [
      FolderBucket(id: 'a', path: 'a', count: 3),
      FolderBucket(id: 'b', path: 'b', count: 2),
    ];

    test('walks buckets in order across page boundaries', () {
      final first = planBucketPages(buckets: buckets, page: 0, size: 2);
      expect(first.map((slice) => (slice.bucketId, slice.start, slice.end)), [
        ('a', 0, 2),
      ]);

      final second = planBucketPages(buckets: buckets, page: 1, size: 2);
      expect(second.map((slice) => (slice.bucketId, slice.start, slice.end)), [
        ('a', 2, 3),
        ('b', 0, 1),
      ]);

      final third = planBucketPages(buckets: buckets, page: 2, size: 2);
      expect(third.map((slice) => (slice.bucketId, slice.start, slice.end)), [
        ('b', 1, 2),
      ]);

      expect(planBucketPages(buckets: buckets, page: 3, size: 2), isEmpty);
    });

    test('a page can span more than two buckets', () {
      const many = [
        FolderBucket(id: 'a', path: 'a', count: 1),
        FolderBucket(id: 'b', path: 'b', count: 1),
        FolderBucket(id: 'c', path: 'c', count: 1),
      ];
      final slices = planBucketPages(buckets: many, page: 0, size: 3);
      expect(slices.map((slice) => slice.bucketId), ['a', 'b', 'c']);
    });
  });
}
