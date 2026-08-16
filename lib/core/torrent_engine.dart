import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../models/app_settings.dart';

class TorrentEngine extends ChangeNotifier {
  static TorrentEngine? _instance;
  static TorrentEngine get instance => _instance ??= TorrentEngine._();

  TorrentEngine._();

  LibtorrentFlutter? _engine;
  bool _initialized = false;
  bool get initialized => _initialized;

  Map<int, TorrentInfo> _torrents = {};
  Map<int, TorrentInfo> get torrents => Map.unmodifiable(_torrents);

  List<TorrentInfo> get torrentList =>
      _torrents.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  Map<int, StreamInfo> _streams = {};
  Map<int, StreamInfo> get streams => Map.unmodifiable(_streams);

  String _errorMessage = '';
  String get errorMessage => _errorMessage;

  Future<void> init(AppSettings settings) async {
    if (_initialized) return;
    try {
      String savePath = settings.savePath;
      if (savePath.isEmpty) {
        // Use Downloads directory on Android
        if (Platform.isAndroid) {
          savePath = '/storage/emulated/0/Download/TorrentX';
        } else {
          savePath = Directory.systemTemp.path;
        }
      }

      // Ensure directory exists
      final dir = Directory(savePath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      await LibtorrentFlutter.init(
        defaultSavePath: savePath,
        downloadLimit: settings.downloadLimitKBs > 0
            ? settings.downloadLimitKBs * 1024
            : 0,
        uploadLimit: settings.uploadLimitKBs > 0
            ? settings.uploadLimitKBs * 1024
            : 0,
        fetchTrackers: true,
        pollInterval: const Duration(milliseconds: 500),
      );

      _engine = LibtorrentFlutter.instance;

      // Listen to torrent updates
      _engine!.torrentUpdates.listen((map) {
        _torrents = map;
        notifyListeners();
      });

      // Listen to stream updates
      _engine!.streamUpdates.listen((map) {
        _streams = map;
        notifyListeners();
      });

      _initialized = true;
      notifyListeners();
    } catch (e) {
      _errorMessage = e.toString();
      notifyListeners();
    }
  }

  // ─── Torrent Operations ─────────────────────────────────────────────────────

  int? addMagnet(String magnetUri, {String? savePath}) {
    if (!_initialized || _engine == null) return null;
    try {
      return _engine!.addMagnet(magnetUri, savePath);
    } catch (e) {
      _errorMessage = 'Failed to add magnet: $e';
      notifyListeners();
      return null;
    }
  }

  int? addTorrentFile(String filePath, {String? savePath}) {
    if (!_initialized || _engine == null) return null;
    try {
      return _engine!.addTorrentFile(filePath, savePath);
    } catch (e) {
      _errorMessage = 'Failed to add torrent file: $e';
      notifyListeners();
      return null;
    }
  }

  void pauseTorrent(int id) {
    _engine?.pauseTorrent(id);
  }

  void resumeTorrent(int id) {
    _engine?.resumeTorrent(id);
  }

  void removeTorrent(int id, {bool deleteFiles = false}) {
    _engine?.removeTorrent(id, deleteFiles: deleteFiles);
    _torrents.remove(id);
    notifyListeners();
  }

  // ─── File Operations ────────────────────────────────────────────────────────

  List<FileInfo> getFiles(int torrentId) {
    if (_engine == null) return [];
    try {
      return _engine!.getFiles(torrentId);
    } catch (e) {
      return [];
    }
  }

  // ─── Streaming ──────────────────────────────────────────────────────────────

  StreamInfo? startStream(int torrentId, {int? fileIndex}) {
    if (_engine == null) return null;
    try {
      return _engine!.startStream(
        torrentId,
        fileIndex: fileIndex,
        maxCacheBytes: 500 * 1024 * 1024,
      );
    } catch (e) {
      _errorMessage = 'Failed to start stream: $e';
      notifyListeners();
      return null;
    }
  }

  void stopStream(int streamId) {
    _engine?.stopStream(streamId);
  }

  void stopAllStreamsForTorrent(int torrentId) {
    _engine?.stopAllStreamsForTorrent(torrentId);
  }

  bool isStreaming(int torrentId) {
    return _engine?.isStreaming(torrentId) ?? false;
  }

  // ─── Speed Limits ───────────────────────────────────────────────────────────

  void setDownloadLimit(int bytesPerSec) {
    _engine?.setDownloadLimit(bytesPerSec);
  }

  void setUploadLimit(int bytesPerSec) {
    _engine?.setUploadLimit(bytesPerSec);
  }

  // ─── Stats ───────────────────────────────────────────────────────────────────

  int get totalDownloadRate {
    return _torrents.values
        .fold(0, (sum, t) => sum + t.downloadRate);
  }

  int get totalUploadRate {
    return _torrents.values
        .fold(0, (sum, t) => sum + t.uploadRate);
  }

  int get activeCount {
    return _torrents.values.where((t) => t.state == TorrentState.downloading).length;
  }

  int get seedingCount {
    return _torrents.values.where((t) => t.state == TorrentState.seeding).length;
  }

  // ─── Cleanup ─────────────────────────────────────────────────────────────────

  @override
  Future<void> dispose() async {
    await _engine?.dispose();
    super.dispose();
  }
}
