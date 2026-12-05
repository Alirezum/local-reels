enum MediaType {
  video,
  image;

  static MediaType fromDb(String value) =>
      value == 'video' ? MediaType.video : MediaType.image;

  String get dbValue => name;

  String get label => this == MediaType.video ? 'Video' : 'Photo';
}

/// One photo or video known to the app. Rows are never hard-deleted so flags
/// and watch history survive a missing file.
class MediaItem {
  const MediaItem({
    required this.assetId,
    required this.sourceId,
    required this.displayName,
    required this.albumPath,
    required this.mediaType,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.modifiedAt,
    required this.firstSeenAt,
    required this.lastSeenAt,
    this.favorite = false,
    this.hidden = false,
    this.broken = false,
    this.available = true,
    this.lastError,
  });

  final String assetId;
  final String sourceId;
  final String displayName;
  final String albumPath;
  final MediaType mediaType;
  final int durationMs;
  final int width;
  final int height;
  final int modifiedAt;
  final bool favorite;
  final bool hidden;
  final bool broken;
  final bool available;
  final int firstSeenAt;
  final int lastSeenAt;
  final String? lastError;

  bool get isVideo => mediaType == MediaType.video;

  Duration get duration => Duration(milliseconds: durationMs);

  MediaItem copyWith({
    String? sourceId,
    String? displayName,
    String? albumPath,
    MediaType? mediaType,
    int? durationMs,
    int? width,
    int? height,
    int? modifiedAt,
    bool? favorite,
    bool? hidden,
    bool? broken,
    bool? available,
    int? firstSeenAt,
    int? lastSeenAt,
    String? lastError,
    bool clearLastError = false,
  }) {
    return MediaItem(
      assetId: assetId,
      sourceId: sourceId ?? this.sourceId,
      displayName: displayName ?? this.displayName,
      albumPath: albumPath ?? this.albumPath,
      mediaType: mediaType ?? this.mediaType,
      durationMs: durationMs ?? this.durationMs,
      width: width ?? this.width,
      height: height ?? this.height,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      favorite: favorite ?? this.favorite,
      hidden: hidden ?? this.hidden,
      broken: broken ?? this.broken,
      available: available ?? this.available,
      firstSeenAt: firstSeenAt ?? this.firstSeenAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }

  Map<String, Object?> toRow() {
    return {
      'asset_id': assetId,
      'source_id': sourceId,
      'display_name': displayName,
      'album_path': albumPath,
      'media_type': mediaType.dbValue,
      'duration_ms': durationMs,
      'width': width,
      'height': height,
      'modified_at': modifiedAt,
      'favorite': favorite ? 1 : 0,
      'hidden': hidden ? 1 : 0,
      'broken': broken ? 1 : 0,
      'available': available ? 1 : 0,
      'first_seen_at': firstSeenAt,
      'last_seen_at': lastSeenAt,
      'last_error': lastError,
    };
  }

  factory MediaItem.fromRow(Map<String, Object?> row) {
    return MediaItem(
      assetId: row['asset_id']! as String,
      sourceId: row['source_id']! as String,
      displayName: row['display_name']! as String,
      albumPath: (row['album_path'] as String?) ?? '',
      mediaType: MediaType.fromDb(row['media_type']! as String),
      durationMs: (row['duration_ms'] as int?) ?? 0,
      width: (row['width'] as int?) ?? 0,
      height: (row['height'] as int?) ?? 0,
      modifiedAt: (row['modified_at'] as int?) ?? 0,
      favorite: ((row['favorite'] as int?) ?? 0) == 1,
      hidden: ((row['hidden'] as int?) ?? 0) == 1,
      broken: ((row['broken'] as int?) ?? 0) == 1,
      available: ((row['available'] as int?) ?? 1) == 1,
      firstSeenAt: (row['first_seen_at'] as int?) ?? 0,
      lastSeenAt: (row['last_seen_at'] as int?) ?? 0,
      lastError: row['last_error'] as String?,
    );
  }
}
