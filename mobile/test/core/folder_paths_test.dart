import 'package:flutter_test/flutter_test.dart';
import 'package:local_reels/core/folder_paths.dart';

void main() {
  group('normalizeAlbumPath', () {
    test('normalizes separators and trims slashes', () {
      expect(
        normalizeAlbumPath(r'Pictures\Screenshots'),
        'Pictures/Screenshots',
      );
      expect(normalizeAlbumPath('/DCIM//Camera/'), 'DCIM/Camera');
      expect(normalizeAlbumPath('  DCIM/Camera  '), 'DCIM/Camera');
      expect(normalizeAlbumPath(''), '');
    });
  });

  group('folderOf', () {
    test('returns the first path segment', () {
      expect(folderOf('DCIM/Camera'), 'DCIM');
      expect(folderOf('DCIM/Camera/'), 'DCIM');
      expect(folderOf('/DCIM//Camera/'), 'DCIM');
      expect(folderOf(r'Pictures\Screenshots'), 'Pictures');
      expect(folderOf('Camera'), 'Camera');
      expect(folderOf('DCIM'), 'DCIM');
    });

    test('maps empty paths to the root folder', () {
      expect(folderOf(''), rootFolder);
      expect(folderOf('/'), rootFolder);
      expect(folderOf('   '), rootFolder);
    });
  });

  group('hasNestedSegments', () {
    test('detects paths below the top-level folder only', () {
      expect(hasNestedSegments('DCIM/Camera'), isTrue);
      expect(hasNestedSegments(r'Pictures\Screenshots'), isTrue);
      expect(hasNestedSegments('/DCIM//Camera/'), isTrue);
      expect(hasNestedSegments('DCIM'), isFalse);
      expect(hasNestedSegments(''), isFalse);
      expect(hasNestedSegments('/'), isFalse);
    });
  });

  group('matchesFolder', () {
    test('includes nested subfolders', () {
      expect(matchesFolder('DCIM/Camera/a.mp4', 'DCIM'), isTrue);
      expect(matchesFolder('DCIM/Screenshots/b.jpg', 'DCIM'), isTrue);
      expect(matchesFolder('DCIM', 'DCIM'), isTrue);
      expect(matchesFolder('DCIM/Camera', 'DCIM/'), isTrue);
    });

    test('does not match a bare prefix', () {
      expect(matchesFolder('DCIMX/Camera/c.mp4', 'DCIM'), isFalse);
      expect(matchesFolder('Pictures/a.jpg', 'DCIM'), isFalse);
    });

    test('matches root only for root media', () {
      expect(matchesFolder('', rootFolder), isTrue);
      expect(matchesFolder('/', rootFolder), isTrue);
      expect(matchesFolder('DCIM/Camera/a.mp4', rootFolder), isFalse);
    });
  });
}
