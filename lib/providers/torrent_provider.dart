import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import '../core/foreground_service.dart';
import '../core/storage_paths.dart';
import '../core/torrent_engine.dart';
import '../models/app_settings.dart';
import '../models/torrent_item.dart';
import '../services/torrent_persistence_service.dart';
import '../utils/formatter.dart';
import 'settings_provider.dart';

class TorrentProvider extends ChangeNotifier {
  final TorrentEngine _engine;
  final SettingsProvider _settingsProvider;
  final TorrentPersistenceService _persistence;
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final Connectivity _connectivity = Connectivity();
  final AppLinks _appLinks = AppLinks();

  final Set<int> _notifiedCompleted = {};
  final Set<int> _wifiPausedIds = {};
  final Set<int> _ratioPausedIds = {};
  final Map<int, SavedTorrentRecord> _recordsById = {};

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  StreamSubscription<Uri>? _linkSub;

  bool _serviceRunning = false;
  bool _notificationsReady = false;
  bool _restored = false;
  bool _isOnWifi = true;
  bool _wifiRestricted = false;
  bool _disposed = false;

  TorrentProvider(
    this._engine,
    this._settingsProvider, {
    TorrentPersistenceService? persistence,
    bool enablePlatformIntegrations = true,
  }) : _persistence = persistence ?? TorrentPersistenceService() {
    _engine.addListener(_onEngineUpdate);
    _settingsProvider.addListener(_onSettingsChanged);

    if (enablePlatformIntegrations) {
      unawaited(_initPlatformIntegrations());
    }
  }

  // ─── Public Read-Only State ─────────────────────────────────────────────────

  bool get initialized => _engine.initialized;
  String get resolvedSavePath => _engine.resolvedSavePath;
  Map<int, TorrentInfo> get torrents => _engine.torrents;
  List<TorrentInfo> get torrentList => _engine.torrentList;
  Map<int, StreamInfo> get streams => _engine.streams;
  String get errorMessage => _engine.errorMessage;
  int get errorSeq => _engine.errorSeq;
  String get libraryVersion => _engine.libraryVersion;

  int get totalDownloadRate => _engine.totalDownloadRate;
  int get totalUploadRate => _engine.totalUploadRate;
  int get activeCount => _engine.activeCount;
  int get seedingCount => _engine.seedingCount;
  int get pausedCount => _engine.pausedCount;

  bool get isOnWifi => _isOnWifi;
  bool get wifiRestricted => _wifiRestricted;

  AppSettings get _settings => _settingsProvider.settings;

  // ─── Initialization ─────────────────────────────────────────────────────────

  Future<void> _initPlatformIntegrations() async {
    await _initNotifications();
    await _initConnectivity();
    _initDeepLinks();
    if (_engine.initialized) {
      await _restoreSavedTorrents();
    }
  }

  Future<void> _initNotifications() async {
    try {
      if (!kIsWeb && Platform.isAndroid) {
        await Permission.notification.request();
      }
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );
      await _notifications.initialize(initSettings);
      _notificationsReady = true;
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _applyConnectivity(results);
      _connectivitySub =
          _connectivity.onConnectivityChanged.listen(_applyConnectivity);
    } catch (e) {
      debugPrint('Connectivity init failed: $e');
    }
  }

  void _initDeepLinks() {
    try {
      _appLinks.getInitialLink().then((uri) {
        if (uri != null) unawaited(_handleIncomingUri(uri));
      }).catchError((Object e) {
        debugPrint('getInitialLink error: $e');
      });
      _linkSub = _appLinks.uriLinkStream.listen(
        (uri) => unawaited(_handleIncomingUri(uri)),
        onError: (Object e) => debugPrint('uriLinkStream error: $e'),
      );
    } catch (e) {
      debugPrint('AppLinks init failed: $e');
    }
  }

  Future<void> _handleIncomingUri(Uri uri) async {
    if (_disposed) return;
    final raw = uri.toString();
    if (uri.scheme == 'magnet' || raw.startsWith('magnet:')) {
      addMagnet(raw);
    } else if (uri.scheme == 'file' && uri.path.toLowerCase().endsWith('.torrent')) {
      await addTorrentFile(uri.toFilePath());
    }
  }

  void _applyConnectivity(List<ConnectivityResult> results) {
    final onWifi = results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet);
    _isOnWifi = onWifi;
    _enforceWifiOnly();
  }

  void _enforceWifiOnly() {
    final restricted = _settings.wifiOnly && !_isOnWifi;
    final changed = restricted != _wifiRestricted;
    _wifiRestricted = restricted;

    if (restricted) {
      for (final entry in _engine.torrents.entries) {
        if (!entry.value.isPaused) {
          _wifiPausedIds.add(entry.key);
          _engine.pauseTorrent(entry.key);
        }
      }
    } else if (_wifiPausedIds.isNotEmpty) {
      final ids = _wifiPausedIds.toList();
      _wifiPausedIds.clear();
      for (final id in ids) {
        if (_engine.torrents.containsKey(id) &&
            !_ratioPausedIds.contains(id)) {
          _engine.resumeTorrent(id);
        }
      }
    }

    if (changed && !_disposed) notifyListeners();
  }

  // ─── Engine & Settings Listeners ────────────────────────────────────────────

  void _onSettingsChanged() {
    _enforceWifiOnly();
    _checkSeedRatios();
  }

  void _onEngineUpdate() {
    if (!_restored && _engine.initialized) {
      unawaited(_restoreSavedTorrents());
    }
    _syncSavedMetadata();
    _checkCompletions();
    _checkSeedRatios();
    unawaited(_updateForegroundService());
    if (!_disposed) notifyListeners();
  }

  void _syncSavedMetadata() {
    bool changed = false;
    for (final entry in _engine.torrents.entries) {
      final rec = _recordsById[entry.key];
      if (rec != null &&
          entry.value.name.isNotEmpty &&
          rec.displayName != entry.value.name) {
        _recordsById[entry.key] = rec.copyWith(displayName: entry.value.name);
        changed = true;
      }
    }
    if (changed) {
      unawaited(_persistRecords());
    }
  }

  void _checkCompletions() {
    for (final entry in _engine.torrents.entries) {
      final id = entry.key;
      final info = entry.value;
      final isComplete = info.progress >= 1.0 &&
          (info.state == TorrentState.seeding ||
              info.state == TorrentState.finished ||
              info.isFinished);

      if (isComplete && !_notifiedCompleted.contains(id)) {
        _notifiedCompleted.add(id);
        if (_settings.showNotifications) {
          unawaited(_showCompletionNotification(id, info));
        }
      } else if (!isComplete && _notifiedCompleted.contains(id)) {
        _notifiedCompleted.remove(id);
      }
    }
  }

  void _checkSeedRatios() {
    if (!_settings.stopSeedOnRatioReached || _settings.seedRatioLimit <= 0) {
      return;
    }
    for (final entry in _engine.torrents.entries) {
      final id = entry.key;
      final info = entry.value;
      if (info.appStatus == TorrentStatus.seeding &&
          info.ratioValue >= _settings.seedRatioLimit &&
          !_ratioPausedIds.contains(id)) {
        _ratioPausedIds.add(id);
        _engine.pauseTorrent(id);
        _setRecordPaused(id, true);
      }
    }
  }

  Future<void> _showCompletionNotification(int id, TorrentInfo info) async {
    if (!_notificationsReady) return;
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'torrentx_complete',
          'Download Complete',
          channelDescription: 'Notifies when a torrent finishes downloading',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        macOS:
            DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );
      await _notifications.show(
        id,
        'Download Complete',
        info.name.isEmpty ? 'A torrent has finished downloading' : info.name,
        details,
      );
    } catch (e) {
      debugPrint('Failed to show notification: $e');
    }
  }

  Future<void> _updateForegroundService() async {
    if (!TorrentForegroundService.isSupported) return;
    final hasActive = _engine.activeCount > 0 || _engine.seedingCount > 0;
    final dlRate = Formatter.formatSpeed(_engine.totalDownloadRate);
    final ulRate = Formatter.formatSpeed(_engine.totalUploadRate);
    final text = '↓ $dlRate  ↑ $ulRate  •  ${_engine.torrentList.length} torrents';

    if (hasActive && !_serviceRunning) {
      await TorrentForegroundService.start(
        title: 'TorrentX is running',
        text: text,
      );
      _serviceRunning = true;
    } else if (!hasActive && _serviceRunning) {
      await TorrentForegroundService.stop();
      _serviceRunning = false;
    } else if (hasActive && _serviceRunning) {
      await TorrentForegroundService.update(
        title: 'TorrentX is running',
        text: text,
      );
    }
  }

  // ─── Persistence ────────────────────────────────────────────────────────────

  Future<void> _restoreSavedTorrents() async {
    if (_restored || !_engine.initialized) return;
    _restored = true;
    final saved = await _persistence.loadAll();
    for (final rec in saved) {
      int? id;
      if (rec.magnetUri != null && rec.magnetUri!.isNotEmpty) {
        id = _engine.addMagnet(rec.magnetUri!, savePath: rec.savePath);
      } else if (rec.torrentFilePath != null &&
          rec.torrentFilePath!.isNotEmpty &&
          await File(rec.torrentFilePath!).exists()) {
        id = _engine.addTorrentFile(rec.torrentFilePath!, savePath: rec.savePath);
      }
      if (id != null) {
        _recordsById[id] = rec;
        if (rec.isPaused || _wifiRestricted) {
          _engine.pauseTorrent(id);
          if (!rec.isPaused && _wifiRestricted) {
            _wifiPausedIds.add(id);
          }
        }
      }
    }
  }

  Future<void> _persistRecords() async {
    await _persistence.saveAll(_recordsById.values.toList());
  }

  void _setRecordPaused(int id, bool paused) {
    final rec = _recordsById[id];
    if (rec != null) {
      _recordsById[id] = rec.copyWith(isPaused: paused);
      unawaited(_persistRecords());
    }
  }

  // ─── Delegated Operations ───────────────────────────────────────────────────

  void clearError() => _engine.clearError();

  int? addMagnet(String uri, {String? savePath}) {
    final trimmed = uri.trim();
    final targetPath = (savePath != null && savePath.trim().isNotEmpty)
        ? savePath.trim()
        : _engine.resolvedSavePath;
    final id = _engine.addMagnet(trimmed, savePath: targetPath);
    if (id != null) {
      _recordsById[id] = SavedTorrentRecord(
        key: 'm_${DateTime.now().microsecondsSinceEpoch}_$id',
        magnetUri: trimmed,
        savePath: targetPath,
        isPaused: _wifiRestricted,
        addedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      if (_wifiRestricted) {
        _wifiPausedIds.add(id);
        _engine.pauseTorrent(id);
      }
      unawaited(_persistRecords());
    }
    return id;
  }

  Future<int?> addTorrentFile(String path, {String? savePath}) async {
    final targetPath = (savePath != null && savePath.trim().isNotEmpty)
        ? savePath.trim()
        : _engine.resolvedSavePath;
    String storedPath = path;
    try {
      storedPath = await _persistence.copyTorrentFile(path);
    } catch (e) {
      debugPrint('Could not copy .torrent file for persistence: $e');
    }
    final id = _engine.addTorrentFile(storedPath, savePath: targetPath);
    if (id != null) {
      _recordsById[id] = SavedTorrentRecord(
        key: 'f_${DateTime.now().microsecondsSinceEpoch}_$id',
        torrentFilePath: storedPath,
        savePath: targetPath,
        isPaused: _wifiRestricted,
        addedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      if (_wifiRestricted) {
        _wifiPausedIds.add(id);
        _engine.pauseTorrent(id);
      }
      unawaited(_persistRecords());
    }
    return id;
  }

  /// Downloads a remote `.torrent` URL to app support storage and adds it.
  Future<int?> addRemoteTorrentUrl(String url, {String? savePath}) async {
    if (url.trim().startsWith('magnet:')) {
      return addMagnet(url, savePath: savePath);
    }
    try {
      final response = await http
          .get(Uri.parse(url.trim()))
          .timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode} downloading .torrent');
      }
      final dir = await StoragePaths.persistedTorrentsDir();
      final file = File(
        '${dir.path}/remote_${DateTime.now().microsecondsSinceEpoch}.torrent',
      );
      await file.writeAsBytes(response.bodyBytes);
      final targetPath = (savePath != null && savePath.trim().isNotEmpty)
          ? savePath.trim()
          : _engine.resolvedSavePath;
      final id = _engine.addTorrentFile(file.path, savePath: targetPath);
      if (id != null) {
        _recordsById[id] = SavedTorrentRecord(
          key: 'r_${DateTime.now().microsecondsSinceEpoch}_$id',
          torrentFilePath: file.path,
          savePath: targetPath,
          isPaused: _wifiRestricted,
          addedAtMs: DateTime.now().millisecondsSinceEpoch,
        );
        if (_wifiRestricted) {
          _wifiPausedIds.add(id);
          _engine.pauseTorrent(id);
        }
        unawaited(_persistRecords());
      }
      return id;
    } catch (e) {
      debugPrint('Failed to fetch remote torrent: $e');
      return null;
    }
  }

  void pauseTorrent(int id) {
    _wifiPausedIds.remove(id);
    _engine.pauseTorrent(id);
    _setRecordPaused(id, true);
  }

  void resumeTorrent(int id) {
    _ratioPausedIds.remove(id);
    _wifiPausedIds.remove(id);
    _engine.resumeTorrent(id);
    _setRecordPaused(id, false);
  }

  void recheckTorrent(int id) => _engine.recheckTorrent(id);

  void pauseAll() {
    for (final id in _engine.torrents.keys.toList()) {
      pauseTorrent(id);
    }
  }

  void resumeAll() {
    for (final id in _engine.torrents.keys.toList()) {
      resumeTorrent(id);
    }
  }

  void removeAllCompleted() {
    final completed = _engine.torrents.entries
        .where((e) => e.value.progress >= 1.0 || e.value.isFinished)
        .map((e) => e.key)
        .toList();
    for (final id in completed) {
      removeTorrent(id);
    }
  }

  void removeTorrent(int id, {bool deleteFiles = false}) {
    _notifiedCompleted.remove(id);
    _wifiPausedIds.remove(id);
    _ratioPausedIds.remove(id);
    final rec = _recordsById.remove(id);
    if (rec?.torrentFilePath != null) {
      unawaited(_persistence.deleteCopiedTorrentFile(rec!.torrentFilePath));
    }
    _engine.removeTorrent(id, deleteFiles: deleteFiles);
    unawaited(_persistRecords());
  }

  List<FileInfo> getFiles(int id) => _engine.getFiles(id);

  void setFilePriorities(int id, List<int> priorities) =>
      _engine.setFilePriorities(id, priorities);

  StreamInfo? startStream(int id, {int fileIndex = -1}) =>
      _engine.startStream(id, fileIndex: fileIndex);

  void stopStream(int streamId) => _engine.stopStream(streamId);

  void stopAllStreamsForTorrent(int torrentId) =>
      _engine.stopAllStreamsForTorrent(torrentId);

  StreamInfo? getStreamInfo(int streamId) => _engine.getStreamInfo(streamId);

  bool isStreaming(int torrentId) => _engine.isStreaming(torrentId);

  @override
  void dispose() {
    _disposed = true;
    _engine.removeListener(_onEngineUpdate);
    _settingsProvider.removeListener(_onSettingsChanged);
    _connectivitySub?.cancel();
    _linkSub?.cancel();
    super.dispose();
  }
}
