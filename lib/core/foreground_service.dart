import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';

class TorrentForegroundService {
  static const Duration _minUpdateInterval = Duration(seconds: 3);
  static DateTime? _lastUpdate;
  static String? _lastText;

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static void init() {
    if (!isSupported) return;
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'torrentx_download',
        channelName: 'TorrentX Download Service',
        channelDescription: 'Shows active download status',
        channelImportance: NotificationChannelImportance.LOW,
        priority: NotificationPriority.LOW,
      ),
      iosNotificationOptions: const IOSNotificationOptions(
        showNotification: false,
        playSound: false,
      ),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.repeat(5000),
        autoRunOnBoot: false,
        autoRunOnMyPackageReplaced: true,
        allowWakeLock: true,
        allowWifiLock: true,
      ),
    );
  }

  static Future<void> start({
    required String title,
    required String text,
  }) async {
    if (!isSupported) return;
    try {
      if (await FlutterForegroundTask.isRunningService) return;
      await FlutterForegroundTask.startService(
        serviceId: 256,
        notificationTitle: title,
        notificationText: text,
      );
      _lastUpdate = DateTime.now();
      _lastText = text;
    } catch (e) {
      debugPrint('ForegroundService.start failed: $e');
    }
  }

  static Future<void> update({
    required String title,
    required String text,
  }) async {
    if (!isSupported) return;
    final now = DateTime.now();
    if (_lastText == text) return;
    if (_lastUpdate != null && now.difference(_lastUpdate!) < _minUpdateInterval) {
      return;
    }
    try {
      if (!await FlutterForegroundTask.isRunningService) return;
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: text,
      );
      _lastUpdate = now;
      _lastText = text;
    } catch (e) {
      debugPrint('ForegroundService.update failed: $e');
    }
  }

  static Future<void> stop() async {
    if (!isSupported) return;
    try {
      if (!await FlutterForegroundTask.isRunningService) return;
      await FlutterForegroundTask.stopService();
      _lastUpdate = null;
      _lastText = null;
    } catch (e) {
      debugPrint('ForegroundService.stop failed: $e');
    }
  }
}
