import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../core/torrent_engine.dart';
import '../core/foreground_service.dart';
import '../utils/formatter.dart';

class TorrentProvider extends ChangeNotifier {
  final TorrentEngine _engine;
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  Set<int> _wasCompleted = {};
  bool _serviceRunning = false;

  TorrentProvider(this._engine) {
    _initNotifications();
    _engine.addListener(_onEngineUpdate);
  }

  void _initNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _notifications.initialize(initSettings);
  }

  void _onEngineUpdate() {
    _checkCompletions();
    _updateForegroundService();
    notifyListeners();
  }

  void _checkCompletions() {
    for (final entry in _engine.torrents.entries) {
      final id = entry.key;
      final info = entry.value;

      final isComplete =
          info.progress >= 1.0 && info.state == TorrentState.seeding;
      final wasComplete = _wasCompleted.contains(id);

      if (isComplete && !wasComplete) {
        _wasCompleted.add(id);
        _showCompletionNotification(info);
      } else if (!isComplete && wasComplete) {
        _wasCompleted.remove(id);
      }
    }
  }

  void _showCompletionNotification(TorrentInfo info) async {
    const details = AndroidNotificationDetails(
      'torrentx_complete',
      'Download Complete',
      channelDescription: 'Notifies when a torrent finishes downloading',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    await _notifications.show(
      info.hashCode,
      '✅ Download Complete',
      info.name.isEmpty ? 'A torrent has finished downloading' : info.name,
      const NotificationDetails(android: details),
    );
  }

  void _updateForegroundService() async {
    final hasActive = _engine.activeCount > 0 || _engine.seedingCount > 0;

    if (hasActive && !_serviceRunning) {
      await TorrentForegroundService.start(
        title: 'TorrentX is running',
        text: _buildServiceText(),
      );
      _serviceRunning = true;
    } else if (!hasActive && _serviceRunning) {
      await TorrentForegroundService.stop();
      _serviceRunning = false;
    } else if (hasActive && _serviceRunning) {
      await TorrentForegroundService.update(
        title: 'TorrentX is running',
        text: _buildServiceText(),
      );
    }
  }

  String _buildServiceText() {
    final dlRate = Formatter.formatSpeed(_engine.totalDownloadRate);
    final ulRate = Formatter.formatSpeed(_engine.totalUploadRate);
    return '↓ $dlRate  ↑ $ulRate  •  ${_engine.torrentList.length} torrents';
  }

  // ─── Delegated operations ───────────────────────────────────────────────────

  int? addMagnet(String uri, {String? savePath}) =>
      _engine.addMagnet(uri, savePath: savePath);

  int? addTorrentFile(String path, {String? savePath}) =>
      _engine.addTorrentFile(path, savePath: savePath);

  void pauseTorrent(int id) => _engine.pauseTorrent(id);
  void resumeTorrent(int id) => _engine.resumeTorrent(id);

  void removeTorrent(int id, {bool deleteFiles = false}) {
    _wasCompleted.remove(id);
    _engine.removeTorrent(id, deleteFiles: deleteFiles);
  }

  List<FileInfo> getFiles(int id) => _engine.getFiles(id);

  StreamInfo? startStream(int id, {int? fileIndex}) =>
      _engine.startStream(id, fileIndex: fileIndex);

  void stopStream(int streamId) => _engine.stopStream(streamId);

  @override
  void dispose() {
    _engine.removeListener(_onEngineUpdate);
    super.dispose();
  }
}
