import 'dart:collection';
import 'dart:typed_data';

/// Bounded least-recently-used cache for thumbnail bytes.
///
/// Entries are keyed by asset id and requested size. Reads refresh recency;
/// writes evict the oldest entries until both the entry and byte limits hold.
class ThumbnailCache {
  ThumbnailCache({this.maxEntries = 80, this.maxBytes = 32 * 1024 * 1024})
    : assert(maxEntries > 0),
      assert(maxBytes > 0);

  final int maxEntries;
  final int maxBytes;

  final LinkedHashMap<String, Uint8List> _entries =
      LinkedHashMap<String, Uint8List>();
  int _totalBytes = 0;

  int get length => _entries.length;
  int get totalBytes => _totalBytes;

  bool containsKey(String key) => _entries.containsKey(key);

  Uint8List? get(String key) {
    final value = _entries.remove(key);
    if (value == null) {
      return null;
    }
    _entries[key] = value;
    return value;
  }

  void put(String key, Uint8List bytes) {
    if (bytes.length > maxBytes) {
      return;
    }
    final existing = _entries.remove(key);
    if (existing != null) {
      _totalBytes -= existing.length;
    }
    _entries[key] = bytes;
    _totalBytes += bytes.length;
    while (_entries.isNotEmpty &&
        (_entries.length > maxEntries || _totalBytes > maxBytes)) {
      final oldestKey = _entries.keys.first;
      final removed = _entries.remove(oldestKey);
      if (removed != null) {
        _totalBytes -= removed.length;
      }
    }
  }

  void clear() {
    _entries.clear();
    _totalBytes = 0;
  }
}
