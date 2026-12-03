/// Identity helpers for device media.
///
/// The platform asset identifier is the only identity used by the app. Display
/// names and album paths are snapshots and are never used for matching.
const String allMediaSourceId = 'all';

String normalizeAssetId(String id) => id.trim();

bool isUsableAssetId(String id) => normalizeAssetId(id).isNotEmpty;
