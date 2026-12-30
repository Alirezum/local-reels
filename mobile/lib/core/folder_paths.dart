/// Folder identity shared by the feed filter and the dashboard.
///
/// The web app groups media by the first path segment (`DCIM` for
/// `DCIM/Camera/a.mp4`), and selecting a folder includes every descendant.
/// Keeping the same rule here makes the two clients agree and fixes the case
/// where choosing a parent folder hid media in its subfolders.
const String rootFolder = '(root)';

/// Normalizes separators and trims leading, trailing, and repeated slashes.
String normalizeAlbumPath(String albumPath) {
  var value = albumPath.replaceAll('\\', '/').trim();
  value = value.replaceAll(RegExp(r'/+'), '/');
  value = value.replaceAll(RegExp(r'^/|/$'), '');
  return value;
}

/// Returns the top-level folder for a stored album path.
String folderOf(String albumPath) {
  final normalized = normalizeAlbumPath(albumPath);
  if (normalized.isEmpty) {
    return rootFolder;
  }
  final slash = normalized.indexOf('/');
  return slash == -1 ? normalized : normalized.substring(0, slash);
}

/// True when [albumPath] is inside [folder], including nested subfolders.
///
/// Matching is segment-aware: `DCIM` matches `DCIM/Camera` but not `DCIMX`.
bool matchesFolder(String albumPath, String folder) {
  final normalizedFolder = normalizeAlbumPath(folder);
  if (normalizedFolder == rootFolder) {
    return normalizeAlbumPath(albumPath).isEmpty;
  }
  if (normalizedFolder.isEmpty) {
    return true;
  }
  final normalizedPath = normalizeAlbumPath(albumPath);
  if (normalizedPath == normalizedFolder) {
    return true;
  }
  return normalizedPath.startsWith('$normalizedFolder/');
}

/// True when a normalized album path contains a folder below its top-level
/// segment (for example `DCIM/Camera`). Root and flat paths are false.
bool hasNestedSegments(String albumPath) {
  return normalizeAlbumPath(albumPath).contains('/');
}
