import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

/// Platform-appropriate directory resolution and writability checks.
class StoragePaths {
  /// Verifies that native code (libtorrent) can create and write files in [path].
  static Future<bool> isDirectoryWritable(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) return false;
    try {
      final dir = Directory(trimmed);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final probe = File(
        '${dir.path}${Platform.pathSeparator}.torrentx_write_test_${DateTime.now().microsecondsSinceEpoch}',
      );
      await probe.writeAsBytes(const [0], flush: true);
      await probe.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Ensures [path] is writable; on Android 11+ requests `MANAGE_EXTERNAL_STORAGE`
  /// when a user selects a shared folder that rejects direct POSIX writes.
  static Future<bool> ensureWritableFolder(String path) async {
    if (await isDirectoryWritable(path)) return true;
    if (!kIsWeb && Platform.isAndroid) {
      final status = await Permission.manageExternalStorage.status;
      if (!status.isGranted) {
        final requested = await Permission.manageExternalStorage.request();
        if (requested.isGranted) {
          return isDirectoryWritable(path);
        }
      }
    }
    return false;
  }
  static Future<String> defaultDownloadPath() async {
    try {
      if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
        final downloads = await getDownloadsDirectory();
        if (downloads != null) {
          final dir = Directory('${downloads.path}/TorrentX');
          if (!await dir.exists()) await dir.create(recursive: true);
          return dir.path;
        }
      }
      if (Platform.isAndroid) {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final dir = Directory('${ext.path}/Downloads');
          if (!await dir.exists()) await dir.create(recursive: true);
          return dir.path;
        }
      }
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/TorrentX');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir.path;
    } catch (_) {
      final dir = Directory('${Directory.systemTemp.path}/TorrentX');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir.path;
    }
  }

  /// Directory where copies of added `.torrent` files are kept for persistence.
  static Future<Directory> persistedTorrentsDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/torrents');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Directory for JSON state files (saved torrents, RSS, search indexers).
  static Future<Directory> appDataDir() async {
    final support = await getApplicationSupportDirectory();
    if (!await support.exists()) await support.create(recursive: true);
    return support;
  }
}
