import '../../core/clock.dart';
import 'media_repository.dart';
import 'media_source.dart';
import 'photo_manager_source.dart';

/// Indexes the active source in pages, publishing the first batch quickly and
/// marking missing rows unavailable only after a complete scan.
class MediaIndexer {
  MediaIndexer({
    required this.source,
    required this.repository,
    this.clock = const SystemClock(),
    this.pageSize = 200,
  });

  final PhotoManagerSource source;
  final MediaRepository repository;
  final Clock clock;
  final int pageSize;

  Future<MediaSource> index(
    MediaSource mediaSource, {
    void Function(int done, int total)? onProgress,
    void Function()? onFirstBatch,
  }) async {
    source.invalidate();
    final total = await source.count(mediaSource);
    final scanStartedAt = clock.nowMs();
    var page = 0;
    var done = 0;

    while (true) {
      final assets = await source.page(mediaSource, page: page, size: pageSize);
      if (assets.isEmpty) {
        break;
      }
      final items = assets
          .map(
            (asset) => asset.toMediaItem(
              sourceId: mediaSource.platformId,
              sourceName: mediaSource.displayName,
              seenAt: scanStartedAt,
            ),
          )
          .toList();
      await repository.upsertAll(items);
      done += assets.length;
      onProgress?.call(done, total);
      if (page == 0) {
        onFirstBatch?.call();
      }
      page++;
      if (assets.length < pageSize) {
        break;
      }
    }

    await repository.markMissingUnavailable(
      sourceId: mediaSource.platformId,
      seenBefore: scanStartedAt,
    );
    await repository.clearBrokenForSource(mediaSource.platformId);
    return mediaSource.copyWith(lastIndexedAt: clock.nowMs());
  }
}
