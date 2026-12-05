import '../../core/ids.dart';

enum SourceKind { library, album, folder }

enum PermissionScope { full, limited, denied }

/// The user's active media source: the whole library, one album, or an Android
/// top-level folder whose nested subfolders are included.
class MediaSource {
  const MediaSource({
    required this.kind,
    required this.platformId,
    required this.displayName,
    this.permissionScope = PermissionScope.denied,
    this.lastIndexedAt = 0,
  });

  factory MediaSource.library({
    PermissionScope permissionScope = PermissionScope.denied,
  }) {
    return MediaSource(
      kind: SourceKind.library,
      platformId: allMediaSourceId,
      displayName: 'All media',
      permissionScope: permissionScope,
    );
  }

  factory MediaSource.album({
    required String platformId,
    required String displayName,
    PermissionScope permissionScope = PermissionScope.denied,
  }) {
    return MediaSource(
      kind: SourceKind.album,
      platformId: platformId,
      displayName: displayName,
      permissionScope: permissionScope,
    );
  }

  /// A top-level folder on Android. Indexing includes nested subfolders.
  factory MediaSource.folder({
    required String platformId,
    required String displayName,
    PermissionScope permissionScope = PermissionScope.denied,
  }) {
    return MediaSource(
      kind: SourceKind.folder,
      platformId: platformId,
      displayName: displayName,
      permissionScope: permissionScope,
    );
  }

  final SourceKind kind;
  final String platformId;
  final String displayName;
  final PermissionScope permissionScope;
  final int lastIndexedAt;

  bool get isConfigured => platformId.isNotEmpty;
  bool get isLibrary => kind == SourceKind.library;
  bool get isAlbum => kind == SourceKind.album;
  bool get isFolder => kind == SourceKind.folder;

  String get kindLabel => switch (kind) {
    SourceKind.library => 'Whole library',
    SourceKind.album => 'Album',
    SourceKind.folder => 'Folder',
  };

  String get permissionLabel => switch (permissionScope) {
    PermissionScope.full => 'Full access',
    PermissionScope.limited => 'Limited access',
    PermissionScope.denied => 'No access',
  };

  MediaSource copyWith({
    SourceKind? kind,
    String? platformId,
    String? displayName,
    PermissionScope? permissionScope,
    int? lastIndexedAt,
  }) {
    return MediaSource(
      kind: kind ?? this.kind,
      platformId: platformId ?? this.platformId,
      displayName: displayName ?? this.displayName,
      permissionScope: permissionScope ?? this.permissionScope,
      lastIndexedAt: lastIndexedAt ?? this.lastIndexedAt,
    );
  }

  Map<String, String> toSettings() {
    return {
      'source.kind': kind.name,
      'source.platform_id': platformId,
      'source.display_name': displayName,
      'source.permission_scope': permissionScope.name,
      'source.last_indexed_at': '$lastIndexedAt',
    };
  }

  static MediaSource? fromSettings(Map<String, String?> values) {
    final platformId = values['source.platform_id'];
    if (platformId == null || platformId.isEmpty) {
      return null;
    }
    final kind = switch (values['source.kind']) {
      'album' => SourceKind.album,
      'folder' => SourceKind.folder,
      _ => SourceKind.library,
    };
    final scope = switch (values['source.permission_scope']) {
      'full' => PermissionScope.full,
      'limited' => PermissionScope.limited,
      _ => PermissionScope.denied,
    };
    return MediaSource(
      kind: kind,
      platformId: platformId,
      displayName: values['source.display_name'] ?? 'All media',
      permissionScope: scope,
      lastIndexedAt: int.tryParse(values['source.last_indexed_at'] ?? '') ?? 0,
    );
  }
}
