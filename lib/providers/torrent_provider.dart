import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
import '../utils/magnet_utils.dart';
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
  final Set<int> _appliedPrioritiesIds = {};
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

  /// Default categories followed by any custom categories present on torrents.
  List<String> get availableCategories {
    final result = <String>[...kDefaultCategories];
    final seen = <String>{...kDefaultCategories};
    for (final rec in _recordsById.values) {
      final normalized = _normalizeCategory(rec.category);
      if (seen.add(normalized)) {
        result.add(normalized);
      }
    }
    return List.unmodifiable(result);
  }

  /// Category assigned to torrent [id], defaulting to `'Uncategorized'`.
  String categoryFor(int id) => _recordsById[id]?.category ?? 'Uncategorized';

  /// Map of torrent IDs to their assigned categories.
  Map<int, String> get categoriesById {
    final map = <int, String>{};
    for (final entry in _recordsById.entries) {
      map[entry.key] = _normalizeCategory(entry.value.category);
    }
    for (final id in _engine.torrents.keys) {
      map.putIfAbsent(id, () => 'Uncategorized');
    }
    return Map.unmodifiable(map);
  }

  /// Magnet URI stored for [id], or one reconstructed from its saved info-hash.
  String? magnetUriFor(int id) {
    final rec = _recordsById[id];
    if (rec == null) return null;
    final magnet = rec.magnetUri;
    if (magnet != null && magnet.isNotEmpty) {
      return magnet;
    }
    final hash = rec.infoHash;
    if (hash != null && hash.isNotEmpty) {
      return MagnetUtils.buildMagnetFromHash(
        hash,
        name: _engine.torrents[id]?.name ?? rec.displayName,
      );
    }
    return null;
  }

  /// Persisted file priority overrides (`fileIndex -> FilePriority`) for [id].
  Map<int, int> filePrioritiesFor(int id) =>
      Map.unmodifiable(_recordsById[id]?.filePriorities ?? const {});

  /// Returns the existing torrent ID matching [magnetOrHash], if any.
  int? findIdByMagnetOrHash(String? magnetOrHash) {
    if (magnetOrHash == null) return null;
    final trimmed = magnetOrHash.trim();
    if (trimmed.isEmpty) return null;
    final targetHash = MagnetUtils.extractInfoHash(trimmed);
    for (final entry in _recordsById.entries) {
      final rec = entry.value;
      if (targetHash != null) {
        final recHash = rec.infoHash?.toLowerCase() ??
            MagnetUtils.extractInfoHash(rec.magnetUri);
        if (recHash != null && recHash == targetHash) {
          return entry.key;
        }
      }
      final recMagnet = rec.magnetUri;
      if (recMagnet != null && recMagnet.trim() == trimmed) {
        return entry.key;
      }
    }
    return null;
  }

  /// Whether a torrent matching [magnetOrHash] is already in the library.
  bool containsMagnetOrHash(String? magnetOrHash) =>
      findIdByMagnetOrHash(magnetOrHash) != null;

  /// Whether a torrent with the given `btih` [infoHash] is already in the library.
  bool containsInfoHash(String infoHash) {
    final target = MagnetUtils.extractInfoHash(infoHash);
    if (target == null) return false;
    for (final rec in _recordsById.values) {
      final recHash = rec.infoHash?.toLowerCase() ??
          MagnetUtils.extractInfoHash(rec.magnetUri);
      if (recHash == target) return true;
    }
    return false;
  }

  AppSettings get _settings => _settingsProvider.settings;

  String _normalizeCategory(String? category) {
    final trimmed = category?.trim() ?? '';
    return trimmed.isEmpty ? 'Uncategorized' : trimmed;
  }

  // ─── Initialization ─────────────────────────────────────────────────────────

  Future<void> _initPlatformIntegrations() async {
    await _initNotifications();
    await _initConnectivity();
    _initDeepLinks();
    if (_engine.initialized) {
      await _restoreSavedTorrents();
    }
  }

  static bool get _supportsLocalNotifications =>
      !kIsWeb &&
      (Platform.isAndroid ||
          Platform.isIOS ||
          Platform.isMacOS ||
          Platform.isLinux);

  Future<void> _initNotifications() async {
    if (!_supportsLocalNotifications) return;
    try {
      if (Platform.isAndroid) {
        await Permission.notification.request();
      }
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: false,
        requestSoundPermission: true,
      );
      const linuxSettings = LinuxInitializationSettings(
        defaultActionName: 'Open notification',
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
        linux: linuxSettings,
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

  static const MethodChannel _contentUriChannel =
      MethodChannel('com.torrentx.torrentx/content_uri');

  String? _lastIncomingUri;
  DateTime? _lastIncomingAt;

  Future<void> _handleIncomingUri(Uri uri) async {
    if (_disposed) return;
    final raw = uri.toString();
    final now = DateTime.now();
    if (_lastIncomingUri == raw &&
        _lastIncomingAt != null &&
        now.difference(_lastIncomingAt!) < const Duration(seconds: 2)) {
      return;
    }
    _lastIncomingUri = raw;
    _lastIncomingAt = now;

    if (uri.scheme == 'magnet' || raw.startsWith('magnet:')) {
      addMagnet(raw);
    } else if (uri.scheme == 'file' &&
        uri.path.toLowerCase().endsWith('.torrent')) {
      await addTorrentFile(uri.toFilePath());
    } else if (!kIsWeb && Platform.isAndroid && uri.scheme == 'content') {
      try {
        final localPath = await _contentUriChannel.invokeMethod<String>(
          'copyContentUri',
          {'uri': raw},
        );
        if (localPath == null || localPath.isEmpty) return;
        await addTorrentFile(localPath);
        try {
          final tempFile = File(localPath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      } catch (e) {
        debugPrint('Failed to handle incoming content URI ($raw): $e');
      }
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
    _applySavedFilePriorities();
    _checkCompletions();
    _checkSeedRatios();
    unawaited(_updateForegroundService());
    if (!_disposed) notifyListeners();
  }

  void _applySavedFilePriorities() {
    for (final entry in _engine.torrents.entries) {
      final id = entry.key;
      final info = entry.value;
      if (!info.hasMetadata || _appliedPrioritiesIds.contains(id)) continue;
      final rec = _recordsById[id];
      if (rec == null || rec.filePriorities.isEmpty) continue;
      final files = _engine.getFiles(id);
      if (files.isEmpty) continue;
      final list = List<int>.generate(
        files.length,
        (i) => rec.filePriorities[i] ?? FilePriority.normal,
      );
      _engine.setFilePriorities(id, list);
      _appliedPrioritiesIds.add(id);
    }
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
    if (!_supportsLocalNotifications || !_notificationsReady) return;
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
        linux: LinuxNotificationDetails(
          category: LinuxNotificationCategory.transferComplete,
          urgency: LinuxNotificationUrgency.normal,
        ),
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

  /// Shows a notification when an RSS auto-download rule adds a torrent.
  Future<void> showRssAutoDownloadNotification({
    required String feedName,
    required String title,
  }) async {
    if (!_supportsLocalNotifications ||
        !_notificationsReady ||
        !_settings.rssNotifyAutoDownload) {
      return;
    }
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'torrentx_rss',
          'RSS Auto-Downloads',
          channelDescription:
              'Notifies when an RSS rule automatically adds a torrent',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        macOS:
            DarwinNotificationDetails(presentAlert: true, presentSound: true),
        linux: LinuxNotificationDetails(
          category: LinuxNotificationCategory.transfer,
          urgency: LinuxNotificationUrgency.low,
        ),
      );
      final notifId = 100000 +
          ((feedName.hashCode ^ title.hashCode) & 0x3FFFFFFF) % 1000000;
      await _notifications.show(
        notifId,
        'RSS Auto-Download • $feedName',
        title.isEmpty ? 'Added a matching torrent' : title,
        details,
      );
    } catch (e) {
      debugPrint('Failed to show RSS notification: $e');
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
      final effectiveSavePath = (rec.savePath.trim().isNotEmpty &&
              await StoragePaths.isDirectoryWritable(rec.savePath))
          ? rec.savePath
          : _engine.resolvedSavePath;
      int? id;
      if (rec.magnetUri != null && rec.magnetUri!.isNotEmpty) {
        id = _engine.addMagnet(rec.magnetUri!, savePath: effectiveSavePath);
      } else if (rec.torrentFilePath != null &&
          rec.torrentFilePath!.isNotEmpty &&
          await File(rec.torrentFilePath!).exists()) {
        id = _engine.addTorrentFile(
          rec.torrentFilePath!,
          savePath: effectiveSavePath,
        );
      }
      if (id != null) {
        final extractedHash =
            rec.infoHash ?? MagnetUtils.extractInfoHash(rec.magnetUri);
        final updatedRec = rec.copyWith(
          savePath: effectiveSavePath,
          infoHash: extractedHash ?? rec.infoHash,
        );
        _recordsById[id] = updatedRec;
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

  int? addMagnet(
    String uri, {
    String? savePath,
    String category = 'Uncategorized',
  }) {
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
        category: _normalizeCategory(category),
        infoHash: MagnetUtils.extractInfoHash(trimmed),
      );
      if (_wifiRestricted) {
        _wifiPausedIds.add(id);
        _engine.pauseTorrent(id);
      }
      unawaited(_persistRecords());
    }
    return id;
  }

  Future<int?> addTorrentFile(
    String path, {
    String? savePath,
    String category = 'Uncategorized',
  }) async {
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
        category: _normalizeCategory(category),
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
  Future<int?> addRemoteTorrentUrl(
    String url, {
    String? savePath,
    String category = 'Uncategorized',
  }) async {
    if (MagnetUtils.isMagnet(url)) {
      return addMagnet(url, savePath: savePath, category: category);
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
          category: _normalizeCategory(category),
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

  void setCategory(int id, String category) {
    final normalized = _normalizeCategory(category);
    final rec = _recordsById[id];
    if (rec != null) {
      if (rec.category == normalized) return;
      _recordsById[id] = rec.copyWith(category: normalized);
    } else if (_engine.torrents.containsKey(id)) {
      final info = _engine.torrents[id]!;
      _recordsById[id] = SavedTorrentRecord(
        key: 'c_${DateTime.now().microsecondsSinceEpoch}_$id',
        savePath: info.savePath,
        isPaused: info.isPaused,
        addedAtMs: DateTime.now().millisecondsSinceEpoch,
        displayName: info.name.isNotEmpty ? info.name : null,
        category: normalized,
      );
    } else {
      return;
    }
    unawaited(_persistRecords());
    if (!_disposed) notifyListeners();
  }

  void setCategoryForMany(Iterable<int> ids, String category) {
    final normalized = _normalizeCategory(category);
    bool changed = false;
    for (final id in ids) {
      final rec = _recordsById[id];
      if (rec != null) {
        if (rec.category != normalized) {
          _recordsById[id] = rec.copyWith(category: normalized);
          changed = true;
        }
      } else if (_engine.torrents.containsKey(id)) {
        final info = _engine.torrents[id]!;
        _recordsById[id] = SavedTorrentRecord(
          key: 'c_${DateTime.now().microsecondsSinceEpoch}_$id',
          savePath: info.savePath,
          isPaused: info.isPaused,
          addedAtMs: DateTime.now().millisecondsSinceEpoch,
          displayName: info.name.isNotEmpty ? info.name : null,
          category: normalized,
        );
        changed = true;
      }
    }
    if (changed) {
      unawaited(_persistRecords());
      if (!_disposed) notifyListeners();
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

  void pauseMany(Iterable<int> ids) {
    for (final id in ids.toList()) {
      pauseTorrent(id);
    }
  }

  void resumeMany(Iterable<int> ids) {
    for (final id in ids.toList()) {
      resumeTorrent(id);
    }
  }

  void removeMany(Iterable<int> ids, {bool deleteFiles = false}) {
    for (final id in ids.toList()) {
      removeTorrent(id, deleteFiles: deleteFiles);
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
    _appliedPrioritiesIds.remove(id);
    final rec = _recordsById.remove(id);
    if (rec?.torrentFilePath != null) {
      unawaited(_persistence.deleteCopiedTorrentFile(rec!.torrentFilePath));
    }
    _engine.removeTorrent(id, deleteFiles: deleteFiles);
    unawaited(_persistRecords());
  }

  List<FileInfo> getFiles(int id) => _engine.getFiles(id);

  void setFilePriorityMap(int id, Map<int, int> priorities, int fileCount) {
    final cleaned = <int, int>{};
    for (final entry in priorities.entries) {
      if (entry.key >= 0 && (fileCount <= 0 || entry.key < fileCount)) {
        cleaned[entry.key] = entry.value;
      }
    }
    if (fileCount > 0) {
      final list = List<int>.generate(
        fileCount,
        (i) => cleaned[i] ?? FilePriority.normal,
      );
      _engine.setFilePriorities(id, list);
      _appliedPrioritiesIds.add(id);
    }
    final rec = _recordsById[id];
    if (rec != null) {
      _recordsById[id] = rec.copyWith(
        filePriorities: Map.unmodifiable(cleaned),
      );
      unawaited(_persistRecords());
    }
    if (!_disposed) notifyListeners();
  }

  void setFilePriorities(int id, List<int> priorities) {
    _engine.setFilePriorities(id, priorities);
    final map = <int, int>{
      for (int i = 0; i < priorities.length; i++) i: priorities[i],
    };
    _appliedPrioritiesIds.add(id);
    final rec = _recordsById[id];
    if (rec != null) {
      _recordsById[id] = rec.copyWith(
        filePriorities: Map.unmodifiable(map),
      );
      unawaited(_persistRecords());
    }
    if (!_disposed) notifyListeners();
  }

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
