import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../../core/clock.dart';
import '../db/app_database.dart';
import '../media/feed_filter.dart';
import '../media/media_source.dart';
import '../../services/discovery/selection.dart';

/// Small persisted preferences. Kept in the same private database as media and
/// watch data so one file holds all app state.
class SettingsStore {
  SettingsStore(this._db, {Clock clock = const SystemClock()}) : _clock = clock;

  final AppDatabase _db;
  final Clock _clock;

  Future<String?> _get(String key) async {
    final rows = await _db.db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) {
      return null;
    }
    return rows.first['value'] as String?;
  }

  Future<void> _set(String key, String value) async {
    await _db.db.insert('settings', {
      'key': key,
      'value': value,
      'updated_at': _clock.nowMs(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<MediaSource?> loadSource() async {
    final rows = await _db.db.query(
      'settings',
      columns: ['key', 'value'],
      where: "key LIKE 'source.%'",
    );
    final values = <String, String?>{
      for (final row in rows) row['key']! as String: row['value'] as String?,
    };
    return MediaSource.fromSettings(values);
  }

  Future<void> saveSource(MediaSource source) async {
    for (final entry in source.toSettings().entries) {
      await _set(entry.key, entry.value);
    }
  }

  Future<void> clearSource() async {
    await _db.db.delete('settings', where: "key LIKE 'source.%'");
  }

  Future<FeedOrder> loadOrder() async {
    final value = await _get('feed.order');
    return value == FeedOrder.random.name
        ? FeedOrder.random
        : FeedOrder.weighted;
  }

  Future<void> saveOrder(FeedOrder order) => _set('feed.order', order.name);

  Future<bool> loadMuted() async {
    final value = await _get('player.muted');
    return value == null ? true : value == '1';
  }

  Future<void> saveMuted(bool muted) => _set('player.muted', muted ? '1' : '0');

  Future<FeedFilter> loadFilter() async {
    return FeedFilter(
      folders: await loadFolders(),
      favoritesOnly: await loadFavoritesOnly(),
    );
  }

  Future<Set<String>> loadFolders() async {
    final value = await _get('feed.folders');
    if (value == null || value.isEmpty) {
      return <String>{};
    }
    try {
      final decoded = jsonDecode(value);
      if (decoded is! List) {
        return <String>{};
      }
      return decoded
          .whereType<String>()
          .where((folder) => folder.isNotEmpty)
          .toSet();
    } on FormatException {
      return <String>{};
    }
  }

  Future<void> saveFolders(Set<String> folders) {
    final sorted = folders.toList()..sort();
    return _set('feed.folders', jsonEncode(sorted));
  }

  Future<bool> loadFavoritesOnly() async =>
      await _get('feed.favorites_only') == '1';

  Future<void> saveFavoritesOnly(bool value) =>
      _set('feed.favorites_only', value ? '1' : '0');

  Future<void> saveFilter(FeedFilter filter) async {
    await saveFolders(filter.folders);
    await saveFavoritesOnly(filter.favoritesOnly);
  }

  Future<int> loadBatchSize() async {
    final parsed = int.tryParse(await _get('batch.size') ?? '');
    if (parsed == null) {
      return 10;
    }
    if (parsed < 1) {
      return 1;
    }
    if (parsed > 500) {
      return 500;
    }
    return parsed;
  }

  Future<void> saveBatchSize(int size) {
    final clamped = size < 1
        ? 1
        : size > 500
        ? 500
        : size;
    return _set('batch.size', '$clamped');
  }

  Future<String?> loadBatchFolder() async {
    final value = (await _get('batch.folder'))?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> saveBatchFolder(String? folder) {
    final value = folder?.trim() ?? '';
    return _set('batch.folder', value);
  }

  Future<void> saveBatchSetup({required int size, String? folder}) async {
    await saveBatchSize(size);
    await saveBatchFolder(folder);
  }
}
