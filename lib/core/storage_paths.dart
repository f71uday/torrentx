import 'dart:io';
import 'package:path_provider/path_provider.dart';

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

  /// Ensures [path] is writable using app-accessible storage (no broad storage
  /// permissions such as `MANAGE_EXTERNAL_STORAGE` required for Google Play).
  static Future<bool> ensureWritableFolder(String path) =>
      isDirectoryWritable(path);
  static Future<String> defaultDownloadPath() async {
    final sep = Platform.pathSeparator;
    try {
      if (Platform.isMacOS || Platform.isLinux || Platform.isWindows) {
        final downloads = await getDownloadsDirectory();
        if (downloads != null) {
          final dir = Directory('${downloads.path}${sep}TorrentX');
          if (!await dir.exists()) await dir.create(recursive: true);
          return dir.path;
        }
      }
      if (Platform.isAndroid) {
        final ext = await getExternalStorageDirectory();
        if (ext != null) {
          final dir = Directory('${ext.path}${sep}Downloads');
          if (!await dir.exists()) await dir.create(recursive: true);
          return dir.path;
        }
      }
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}${sep}TorrentX');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir.path;
    } catch (_) {
      final dir = Directory('${Directory.systemTemp.path}${sep}TorrentX');
      if (!await dir.exists()) await dir.create(recursive: true);
      return dir.path;
    }
  }

  /// Directory where copies of added `.torrent` files are kept for persistence.
  static Future<Directory> persistedTorrentsDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}${Platform.pathSeparator}torrents');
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
