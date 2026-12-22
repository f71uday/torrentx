import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../models/app_settings.dart';
import '../models/torrent_item.dart';
import 'storage_paths.dart';

class TorrentEngine extends ChangeNotifier {
  static TorrentEngine? _instance;
  static TorrentEngine get instance => _instance ??= TorrentEngine._();

  TorrentEngine._();

  LibtorrentFlutter? _engine;
  StreamSubscription<Map<int, TorrentInfo>>? _torrentSub;
  StreamSubscription<Map<int, StreamInfo>>? _streamSub;

  bool _initialized = false;
  bool get initialized => _initialized;

  String _resolvedSavePath = '';
  String get resolvedSavePath => _resolvedSavePath;

  Map<int, TorrentInfo> _torrents = {};
  Map<int, TorrentInfo> get torrents => Map.unmodifiable(_torrents);

  List<TorrentInfo> get torrentList =>
      _torrents.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  Map<int, StreamInfo> _streams = {};
  Map<int, StreamInfo> get streams => Map.unmodifiable(_streams);

  String _errorMessage = '';
  String get errorMessage => _errorMessage;

  int _errorSeq = 0;
  int get errorSeq => _errorSeq;

  String get libraryVersion {
    try {
      return _engine?.libraryVersion ?? '2.1.1';
    } catch (_) {
      return '2.1.1';
    }
  }

  void _reportError(String message) {
    _errorMessage = message;
    _errorSeq++;
    notifyListeners();
  }

  void clearError() {
    if (_errorMessage.isEmpty) return;
    _errorMessage = '';
    notifyListeners();
  }

  Future<void> init(AppSettings settings) async {
    if (_initialized) return;
    try {
      String savePath = settings.savePath.trim();
      final fallbackPath = await StoragePaths.defaultDownloadPath();
      if (savePath.isEmpty) {
        savePath = fallbackPath;
      } else if (!await StoragePaths.isDirectoryWritable(savePath)) {
        _reportError(
          'No write access to "$savePath". Using default folder instead. '
          'Re-select it in Settings to grant All Files Access.',
        );
        savePath = fallbackPath;
      }
      _resolvedSavePath = savePath;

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
      _engine!.configureSession(settings.toBtConfig());

      _torrentSub = _engine!.torrentUpdates.listen((map) {
        _torrents = map;
        notifyListeners();
      });

      _streamSub = _engine!.streamUpdates.listen((map) {
        _streams = map;
        notifyListeners();
      });

      _initialized = true;
      notifyListeners();
    } catch (e) {
      _reportError('Failed to initialize torrent engine: $e');
    }
  }

  Future<void> applySettings(AppSettings settings) async {
    if (!_initialized || _engine == null) return;
    try {
      final candidate = settings.savePath.trim();
      if (candidate.isNotEmpty) {
        if (await StoragePaths.isDirectoryWritable(candidate)) {
          _resolvedSavePath = candidate;
        } else {
          _resolvedSavePath = await StoragePaths.defaultDownloadPath();
          _reportError(
            'No write access to "$candidate". Using default folder instead.',
          );
        }
      } else {
        _resolvedSavePath = await StoragePaths.defaultDownloadPath();
      }
      _engine!.setDownloadLimit(
        settings.downloadLimitKBs > 0 ? settings.downloadLimitKBs * 1024 : 0,
      );
      _engine!.setUploadLimit(
        settings.uploadLimitKBs > 0 ? settings.uploadLimitKBs * 1024 : 0,
      );
      _engine!.configureSession(settings.toBtConfig());
    } catch (e) {
      _reportError('Failed to apply engine settings: $e');
    }
  }

  // ─── Torrent Operations ─────────────────────────────────────────────────────

  int? addMagnet(String magnetUri, {String? savePath}) {
    if (!_initialized || _engine == null) {
      _reportError('Torrent engine is not initialized');
      return null;
    }
    try {
      final path = (savePath != null && savePath.trim().isNotEmpty)
          ? savePath.trim()
          : _resolvedSavePath;
      return _engine!.addMagnet(magnetUri, path);
    } catch (e) {
      _reportError('Failed to add magnet: $e');
      return null;
    }
  }

  int? addTorrentFile(String filePath, {String? savePath}) {
    if (!_initialized || _engine == null) {
      _reportError('Torrent engine is not initialized');
      return null;
    }
    try {
      final path = (savePath != null && savePath.trim().isNotEmpty)
          ? savePath.trim()
          : _resolvedSavePath;
      return _engine!.addTorrentFile(filePath, path);
    } catch (e) {
      _reportError('Failed to add torrent file: $e');
      return null;
    }
  }

  void pauseTorrent(int id) {
    try {
      _engine?.pauseTorrent(id);
    } catch (e) {
      _reportError('Failed to pause torrent: $e');
    }
  }

  void resumeTorrent(int id) {
    try {
      _engine?.resumeTorrent(id);
    } catch (e) {
      _reportError('Failed to resume torrent: $e');
    }
  }

  void recheckTorrent(int id) {
    try {
      _engine?.recheckTorrent(id);
    } catch (e) {
      _reportError('Failed to recheck torrent: $e');
    }
  }

  void removeTorrent(int id, {bool deleteFiles = false}) {
    try {
      _engine?.stopAllStreamsForTorrent(id);
      _engine?.removeTorrent(id, deleteFiles: deleteFiles);
      _torrents = Map<int, TorrentInfo>.from(_torrents)..remove(id);
      notifyListeners();
    } catch (e) {
      _reportError('Failed to remove torrent: $e');
    }
  }

  // ─── File Operations ────────────────────────────────────────────────────────

  List<FileInfo> getFiles(int torrentId) {
    if (_engine == null) return [];
    try {
      return _engine!.getFiles(torrentId);
    } catch (e) {
      _reportError('Failed to load file list: $e');
      return [];
    }
  }

  void setFilePriorities(int torrentId, List<int> priorities) {
    if (_engine == null) return;
    try {
      _engine!.setFilePriorities(torrentId, priorities);
    } catch (e) {
      _reportError('Failed to update file priorities: $e');
    }
  }

  // ─── Streaming ──────────────────────────────────────────────────────────────

  StreamInfo? startStream(int torrentId, {int fileIndex = -1}) {
    if (_engine == null) return null;
    try {
      final stream = _engine!.startStream(
        torrentId,
        fileIndex: fileIndex,
        maxCacheBytes: 256 * 1024 * 1024,
      );
      _engine!.preloadStream(stream.id);
      return stream;
    } catch (e) {
      _reportError('Failed to start stream: $e');
      return null;
    }
  }

  void stopStream(int streamId) {
    try {
      _engine?.stopStream(streamId);
    } catch (e) {
      debugPrint('stopStream error: $e');
    }
  }

  void stopAllStreamsForTorrent(int torrentId) {
    try {
      _engine?.stopAllStreamsForTorrent(torrentId);
    } catch (e) {
      debugPrint('stopAllStreamsForTorrent error: $e');
    }
  }

  StreamInfo? getStreamInfo(int streamId) => _engine?.getStreamInfo(streamId);

  bool isStreaming(int torrentId) => _engine?.isStreaming(torrentId) ?? false;

  // ─── Speed Limits ───────────────────────────────────────────────────────────

  void setDownloadLimit(int bytesPerSec) =>
      _engine?.setDownloadLimit(bytesPerSec);

  void setUploadLimit(int bytesPerSec) => _engine?.setUploadLimit(bytesPerSec);

  // ─── Stats ───────────────────────────────────────────────────────────────────

  int get totalDownloadRate =>
      _torrents.values.fold(0, (sum, t) => sum + t.downloadRate);

  int get totalUploadRate =>
      _torrents.values.fold(0, (sum, t) => sum + t.uploadRate);

  int get activeCount => _torrents.values.where((t) {
        final s = t.appStatus;
        return s == TorrentStatus.downloading ||
            s == TorrentStatus.metadata ||
            s == TorrentStatus.checking ||
            s == TorrentStatus.queued;
      }).length;

  int get seedingCount => _torrents.values
      .where((t) => t.appStatus == TorrentStatus.seeding)
      .length;

  int get pausedCount => _torrents.values
      .where((t) => t.appStatus == TorrentStatus.paused)
      .length;

  // ─── Cleanup ─────────────────────────────────────────────────────────────────

  @override
  Future<void> dispose() async {
    await _torrentSub?.cancel();
    await _streamSub?.cancel();
    await _engine?.dispose();
    super.dispose();
  }
}
