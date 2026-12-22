import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../core/storage_paths.dart';
import '../models/torrent_item.dart';

class TorrentPersistenceService {
  static const String _fileName = 'saved_torrents.json';

  Future<File> _stateFile() async {
    final dir = await StoragePaths.appDataDir();
    return File('${dir.path}/$_fileName');
  }

  Future<List<SavedTorrentRecord>> loadAll() async {
    try {
      final file = await _stateFile();
      if (!await file.exists()) return [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SavedTorrentRecord.fromJson)
          .toList();
    } catch (e) {
      debugPrint('Failed to load persisted torrents: $e');
      return [];
    }
  }

  Future<void> saveAll(List<SavedTorrentRecord> records) async {
    try {
      final file = await _stateFile();
      final encoded = jsonEncode(records.map((r) => r.toJson()).toList());
      await file.writeAsString(encoded);
    } catch (e) {
      debugPrint('Failed to save persisted torrents: $e');
    }
  }

  /// Copies a `.torrent` file into app support storage so it survives cache eviction.
  Future<String> copyTorrentFile(String sourcePath) async {
    final src = File(sourcePath);
    final dir = await StoragePaths.persistedTorrentsDir();
    final name = '${DateTime.now().microsecondsSinceEpoch}_${src.uri.pathSegments.last}';
    final dest = File('${dir.path}/$name');
    await src.copy(dest.path);
    return dest.path;
  }

  Future<void> deleteCopiedTorrentFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final dir = await StoragePaths.persistedTorrentsDir();
      if (!path.startsWith(dir.path)) return;
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }
}
