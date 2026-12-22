import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// Platform-appropriate directory resolution without requiring broad storage permissions.
class StoragePaths {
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
