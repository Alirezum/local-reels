import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

import '../../core/folder_paths.dart';
import 'folder_sources.dart';
import 'media_item.dart';
import 'media_source.dart';
import 'thumbnail_cache.dart';

class MediaAlbum {
  const MediaAlbum({
    required this.id,
    required this.name,
    required this.count,
    required this.isAll,
    this.isFolder = false,
    this.includesSubfolders = false,
  });

  final String id;
  final String name;
  final int count;
  final bool isAll;

  /// True when this entry aggregates Android media-store buckets beneath one
  /// top-level folder. Album entries on iOS keep this false.
  final bool isFolder;

  /// True only when an Android folder group includes a nested bucket.
  final bool includesSubfolders;
}

class LibraryAsset {
  const LibraryAsset({
    required this.id,
    required this.displayName,
    required this.albumPath,
    required this.mediaType,
    required this.durationMs,
    required this.width,
    required this.height,
    required this.modifiedAt,
  });

  final String id;
  final String displayName;
  final String albumPath;
  final MediaType mediaType;
  final int durationMs;
  final int width;
  final int height;
  final int modifiedAt;

  MediaItem toMediaItem({
    required String sourceId,
    required String sourceName,
    required int seenAt,
  }) {
    return MediaItem(
      assetId: id,
      sourceId: sourceId,
      displayName: displayName,
      albumPath: albumPath.isEmpty ? sourceName : albumPath,
      mediaType: mediaType,
      durationMs: durationMs,
      width: width,
      height: height,
      modifiedAt: modifiedAt,
      firstSeenAt: seenAt,
      lastSeenAt: seenAt,
    );
  }
}

/// The only adapter that touches the platform media library. Everything else
/// in the app talks to repositories and pure logic, which keeps tests fast.
class PhotoManagerSource {
  PhotoManagerSource({
    this.availabilityTimeout = const Duration(seconds: 4),
    this.fileTimeout = const Duration(seconds: 20),
    this.thumbnailTimeout = const Duration(seconds: 15),
    ThumbnailCache? thumbnailCache,
    Future<AssetEntity?> Function(String assetId)? assetLookup,
    Future<bool> Function(AssetEntity asset)? localAvailability,
    Future<File?> Function(AssetEntity asset)? fileLookup,
    Future<Uint8List?> Function(AssetEntity asset, int width, int height)?
    thumbnailLookup,
  }) : _thumbnailCache = thumbnailCache ?? ThumbnailCache(),
       _assetLookup = assetLookup ?? AssetEntity.fromId,
       _localAvailability =
           localAvailability ?? ((asset) => asset.isLocallyAvailable()),
       _fileLookup = fileLookup ?? ((asset) => asset.file),
       _thumbnailLookup =
           thumbnailLookup ??
           ((asset, width, height) => asset.thumbnailDataWithSize(
             ThumbnailSize(width, height),
             quality: 88,
           ));

  final Duration availabilityTimeout;
  final Duration fileTimeout;
  final Duration thumbnailTimeout;
  final ThumbnailCache _thumbnailCache;
  final Map<String, List<AssetPathEntity>> _pathCache =
      <String, List<AssetPathEntity>>{};
  final Map<String, int> _countCache = <String, int>{};
  final Map<String, Future<Uint8List?>> _thumbnailRequests =
      <String, Future<Uint8List?>>{};
  final Future<AssetEntity?> Function(String assetId) _assetLookup;
  final Future<bool> Function(AssetEntity asset) _localAvailability;
  final Future<File?> Function(AssetEntity asset) _fileLookup;
  final Future<Uint8List?> Function(AssetEntity asset, int width, int height)
  _thumbnailLookup;
  int _cacheGeneration = 0;

  FilterOptionGroup get _filter => FilterOptionGroup(
    imageOption: const FilterOption(needTitle: true),
    videoOption: const FilterOption(needTitle: true),
    orders: const [OrderOption(type: OrderOptionType.createDate, asc: false)],
  );

  /// Clears resolved buckets and cached thumbnails so the next index run sees
  /// new or moved media and stale bytes are never reused.
  void invalidate() {
    _cacheGeneration++;
    _pathCache.clear();
    _countCache.clear();
    _thumbnailCache.clear();
    _thumbnailRequests.clear();
  }

  Future<PermissionScope> requestPermission() async {
    final state = await PhotoManager.requestPermissionExtend();
    return _mapPermission(state);
  }

  Future<PermissionScope> currentPermission() async {
    final state = await PhotoManager.getPermissionState(
      requestOption: const PermissionRequestOption(),
    );
    return _mapPermission(state);
  }

  Future<void> openSystemSettings() => PhotoManager.openSetting();

  PermissionScope _mapPermission(PermissionState state) {
    return switch (state) {
      PermissionState.authorized => PermissionScope.full,
      PermissionState.limited => PermissionScope.limited,
      PermissionState.notDetermined => PermissionScope.denied,
      PermissionState.denied => PermissionScope.denied,
      PermissionState.restricted => PermissionScope.denied,
    };
  }

  Future<List<AssetPathEntity>> _allPaths() {
    return PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: false,
      filterOption: _filter,
    );
  }

  /// Lists selectable sources.
  ///
  /// Android exposes flat media-store buckets, so they are aggregated into
  /// top-level folders whose counts include every nested bucket. iOS has no
  /// filesystem paths, so it keeps listing albums.
  Future<List<MediaAlbum>> albums() async {
    final paths = await _allPaths();
    final albums = <MediaAlbum>[];

    AssetPathEntity? allPath;
    for (final path in paths) {
      if (path.isAll) {
        allPath = path;
        break;
      }
    }
    if (allPath != null) {
      albums.add(
        MediaAlbum(
          id: allPath.id,
          name: 'All media',
          count: await allPath.assetCountAsync,
          isAll: true,
        ),
      );
    }

    if (Platform.isAndroid) {
      final buckets = <FolderBucket>[];
      for (final path in paths) {
        if (path.isAll) {
          continue;
        }
        final relative = await path.relativePathAsync;
        buckets.add(
          FolderBucket(
            id: path.id,
            path: (relative == null || relative.isEmpty) ? path.name : relative,
            count: await path.assetCountAsync,
          ),
        );
      }
      for (final group in groupFolderBuckets(buckets)) {
        albums.add(
          MediaAlbum(
            id: group.name,
            name: group.name == rootFolder ? 'Root folder' : group.name,
            count: group.count,
            isAll: false,
            isFolder: true,
            includesSubfolders: group.includesSubfolders,
          ),
        );
      }
    } else {
      for (final path in paths) {
        if (path.isAll) {
          continue;
        }
        albums.add(
          MediaAlbum(
            id: path.id,
            name: path.name,
            count: await path.assetCountAsync,
            isAll: false,
          ),
        );
      }
    }

    albums.sort((a, b) {
      if (a.isAll != b.isAll) {
        return a.isAll ? -1 : 1;
      }
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return albums;
  }

  Future<List<AssetPathEntity>> _pathsFor(MediaSource source) async {
    final cacheKey = '${source.kind.name}:${source.platformId}';
    final cached = _pathCache[cacheKey];
    if (cached != null) {
      return cached;
    }
    final paths = await _allPaths();
    final resolved = <AssetPathEntity>[];
    if (source.isLibrary) {
      for (final path in paths) {
        if (path.isAll) {
          resolved.add(path);
          break;
        }
      }
    } else if (source.isFolder) {
      for (final path in paths) {
        if (path.isAll) {
          continue;
        }
        final relative = await path.relativePathAsync;
        final candidate = (relative == null || relative.isEmpty)
            ? path.name
            : relative;
        if (matchesFolder(candidate, source.platformId)) {
          resolved.add(path);
        }
      }
    } else {
      for (final path in paths) {
        if (path.id == source.platformId) {
          resolved.add(path);
          break;
        }
      }
    }
    _pathCache[cacheKey] = resolved;
    return resolved;
  }

  Future<int> _countFor(AssetPathEntity path) async {
    final cached = _countCache[path.id];
    if (cached != null) {
      return cached;
    }
    final count = await path.assetCountAsync;
    _countCache[path.id] = count;
    return count;
  }

  Future<int> count(MediaSource source) async {
    final paths = await _pathsFor(source);
    var total = 0;
    for (final path in paths) {
      total += await _countFor(path);
    }
    return total;
  }

  /// Pages across every bucket beneath a folder source while preserving the
  /// indexer's fixed page size.
  Future<List<LibraryAsset>> page(
    MediaSource source, {
    required int page,
    required int size,
  }) async {
    final paths = await _pathsFor(source);
    if (paths.isEmpty) {
      return const [];
    }
    final counts = <String, int>{};
    for (final path in paths) {
      counts[path.id] = await _countFor(path);
    }

    final assets = <LibraryAsset>[];
    var offset = page * size;
    for (final path in paths) {
      final count = counts[path.id] ?? 0;
      if (offset >= count) {
        offset -= count;
        continue;
      }
      var start = offset;
      offset = 0;
      while (assets.length < size && start < count) {
        final end = math.min(count, start + (size - assets.length));
        final entities = await path.getAssetListRange(start: start, end: end);
        if (entities.isEmpty) {
          break;
        }
        assets.addAll(
          entities.map(
            (entity) => _toLibraryAsset(entity, fallbackAlbumPath: path.name),
          ),
        );
        start += entities.length;
      }
      if (assets.length >= size) {
        break;
      }
    }
    return assets;
  }

  LibraryAsset _toLibraryAsset(
    AssetEntity entity, {
    required String fallbackAlbumPath,
  }) {
    final title = entity.title?.trim();
    final type = entity.type == AssetType.video
        ? MediaType.video
        : MediaType.image;
    final relative = entity.relativePath;
    return LibraryAsset(
      id: entity.id,
      displayName: (title == null || title.isEmpty)
          ? (type == MediaType.video ? 'Untitled video' : 'Untitled photo')
          : title,
      albumPath: (relative == null || relative.isEmpty)
          ? fallbackAlbumPath
          : relative,
      mediaType: type,
      durationMs: entity.duration * 1000,
      width: entity.width,
      height: entity.height,
      modifiedAt: entity.modifiedDateTime.millisecondsSinceEpoch,
    );
  }

  Future<AssetEntity?> _resolveAsset(String assetId) async {
    try {
      return await _assetLookup(assetId).timeout(availabilityTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _isLocallyAvailable(AssetEntity asset) async {
    try {
      return await _localAvailability(asset).timeout(availabilityTimeout);
    } catch (_) {
      return false;
    }
  }

  /// Returns a playback file, or null when the asset is gone or not available
  /// locally (for example an iCloud-only asset). Never fetches from a network.
  Future<File?> fileFor(String assetId) async {
    try {
      final asset = await _resolveAsset(assetId);
      if (asset == null || !await _isLocallyAvailable(asset)) {
        return null;
      }
      return await _fileLookup(asset).timeout(fileTimeout);
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> thumbnailFor(
    String assetId, {
    required int width,
    required int height,
  }) {
    final key = '$assetId:$width:$height';
    final cached = _thumbnailCache.get(key);
    if (cached != null) {
      return Future<Uint8List?>.value(cached);
    }
    final inFlight = _thumbnailRequests[key];
    if (inFlight != null) {
      return inFlight;
    }
    final generation = _cacheGeneration;
    final request = _loadThumbnail(
      assetId,
      width: width,
      height: height,
      key: key,
      generation: generation,
    );
    late final Future<Uint8List?> tracked;
    tracked = request.whenComplete(() {
      if (identical(_thumbnailRequests[key], tracked)) {
        _thumbnailRequests.remove(key);
      }
    });
    _thumbnailRequests[key] = tracked;
    return tracked;
  }

  Future<Uint8List?> _loadThumbnail(
    String assetId, {
    required int width,
    required int height,
    required String key,
    required int generation,
  }) async {
    try {
      final asset = await _resolveAsset(assetId);
      if (asset == null || !await _isLocallyAvailable(asset)) {
        return null;
      }
      final bytes = await _thumbnailLookup(
        asset,
        width,
        height,
      ).timeout(thumbnailTimeout);
      if (bytes != null && generation == _cacheGeneration) {
        _thumbnailCache.put(key, bytes);
      }
      return bytes;
    } catch (_) {
      return null;
    }
  }
}
