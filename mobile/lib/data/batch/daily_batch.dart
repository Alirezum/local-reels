import 'dart:convert';

/// One persisted daily batch.
///
/// The ordered [assetIds] are the feed order. They are never reshuffled when the
/// batch is rendered again; randomness only happens when the batch is created.
class DailyBatch {
  DailyBatch({
    required this.date,
    required this.size,
    required this.folder,
    required List<String> assetIds,
    required this.createdAt,
  }) : assetIds = List<String>.unmodifiable(assetIds);

  final String date;
  final int size;
  final String? folder;
  final List<String> assetIds;
  final int createdAt;

  factory DailyBatch.fromRow(Map<String, Object?> row) {
    return DailyBatch(
      date: row['date']! as String,
      size: (row['size'] as int?) ?? 0,
      folder: _folder(row['folder'] as String?),
      assetIds: parseAssetIds(row['asset_ids'] as String?),
      createdAt: (row['created_at'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toRow() {
    return {
      'date': date,
      'size': size,
      'folder': folder,
      'asset_ids': jsonEncode(assetIds),
      'created_at': createdAt,
    };
  }

  static String? _folder(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  /// Parses stored JSON, dropping malformed values, blanks, and duplicates while
  /// preserving the first-seen order.
  static List<String> parseAssetIds(String? value) {
    if (value == null || value.isEmpty) {
      return const <String>[];
    }
    Object? decoded;
    try {
      decoded = jsonDecode(value);
    } on FormatException {
      return const <String>[];
    }
    if (decoded is! List) {
      return const <String>[];
    }
    final ids = <String>[];
    final seen = <String>{};
    for (final entry in decoded) {
      if (entry is! String || entry.isEmpty || !seen.add(entry)) {
        continue;
      }
      ids.add(entry);
    }
    return List<String>.unmodifiable(ids);
  }
}
