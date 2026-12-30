import '../../core/folder_paths.dart';
import 'media_item.dart';

/// The feed's persisted folder and favorites filter.
///
/// Folder keys are top-level path segments ([folderOf]); selecting one includes
/// every nested subfolder, matching the web app's recursive folder semantics.
class FeedFilter {
  const FeedFilter({
    this.folders = const <String>{},
    this.favoritesOnly = false,
  });

  static const FeedFilter none = FeedFilter();

  final Set<String> folders;
  final bool favoritesOnly;

  bool get isActive => folders.isNotEmpty || favoritesOnly;

  bool matches(MediaItem item) {
    if (favoritesOnly && !item.favorite) {
      return false;
    }
    if (folders.isEmpty) {
      return true;
    }
    return folders.any((folder) => matchesFolder(item.albumPath, folder));
  }

  FeedFilter copyWith({Set<String>? folders, bool? favoritesOnly}) {
    return FeedFilter(
      folders: folders ?? this.folders,
      favoritesOnly: favoritesOnly ?? this.favoritesOnly,
    );
  }
}

/// One selectable top-level folder with its eligible item count.
class FolderOption {
  const FolderOption({
    required this.name,
    required this.count,
    this.includesSubfolders = false,
  });

  final String name;
  final int count;

  /// True only when at least one eligible item lives in a nested descendant
  /// folder below this top-level folder.
  final bool includesSubfolders;
}
