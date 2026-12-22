import 'package:flutter/material.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  // Download settings
  final int downloadLimitKBs; // 0 = unlimited
  final int uploadLimitKBs; // 0 = unlimited
  final String savePath; // empty = platform default
  final int connectionsLimit; // BtConfig.connectionsLimit (per reader/session)
  final bool wifiOnly;

  // Protocol & Privacy (backed by libtorrent_flutter BtConfig)
  final bool forceEncrypt;
  final bool enableDht;
  final bool enableUtp;
  final bool enableUpnp;

  // Seeding
  final double seedRatioLimit; // 0 = no limit
  final bool stopSeedOnRatioReached;

  // UI & Notifications
  final ThemeMode themeMode;
  final bool showNotifications;
  final bool confirmOnDelete;

  // RSS
  final int rssRefreshIntervalMinutes; // 0 = manual only
  final bool rssNotifyAutoDownload;

  const AppSettings({
    this.downloadLimitKBs = 0,
    this.uploadLimitKBs = 0,
    this.savePath = '',
    this.connectionsLimit = 50,
    this.wifiOnly = false,
    this.forceEncrypt = false,
    this.enableDht = true,
    this.enableUtp = true,
    this.enableUpnp = true,
    this.seedRatioLimit = 0,
    this.stopSeedOnRatioReached = false,
    this.themeMode = ThemeMode.dark,
    this.showNotifications = true,
    this.confirmOnDelete = true,
    this.rssRefreshIntervalMinutes = 30,
    this.rssNotifyAutoDownload = true,
  });

  AppSettings copyWith({
    int? downloadLimitKBs,
    int? uploadLimitKBs,
    String? savePath,
    int? connectionsLimit,
    bool? wifiOnly,
    bool? forceEncrypt,
    bool? enableDht,
    bool? enableUtp,
    bool? enableUpnp,
    double? seedRatioLimit,
    bool? stopSeedOnRatioReached,
    ThemeMode? themeMode,
    bool? showNotifications,
    bool? confirmOnDelete,
    int? rssRefreshIntervalMinutes,
    bool? rssNotifyAutoDownload,
  }) {
    return AppSettings(
      downloadLimitKBs: downloadLimitKBs ?? this.downloadLimitKBs,
      uploadLimitKBs: uploadLimitKBs ?? this.uploadLimitKBs,
      savePath: savePath ?? this.savePath,
      connectionsLimit: connectionsLimit ?? this.connectionsLimit,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      forceEncrypt: forceEncrypt ?? this.forceEncrypt,
      enableDht: enableDht ?? this.enableDht,
      enableUtp: enableUtp ?? this.enableUtp,
      enableUpnp: enableUpnp ?? this.enableUpnp,
      seedRatioLimit: seedRatioLimit ?? this.seedRatioLimit,
      stopSeedOnRatioReached:
          stopSeedOnRatioReached ?? this.stopSeedOnRatioReached,
      themeMode: themeMode ?? this.themeMode,
      showNotifications: showNotifications ?? this.showNotifications,
      confirmOnDelete: confirmOnDelete ?? this.confirmOnDelete,
      rssRefreshIntervalMinutes:
          rssRefreshIntervalMinutes ?? this.rssRefreshIntervalMinutes,
      rssNotifyAutoDownload:
          rssNotifyAutoDownload ?? this.rssNotifyAutoDownload,
    );
  }

  /// Build a [BtConfig] matching these settings for [LibtorrentFlutter.configureSession].
  BtConfig toBtConfig() => BtConfig(
        connectionsLimit: connectionsLimit.clamp(5, 500),
        forceEncrypt: forceEncrypt,
        disableDht: !enableDht,
        disableUtp: !enableUtp,
        disableUpnp: !enableUpnp,
        downloadRateLimit: downloadLimitKBs.clamp(0, 1000000),
        uploadRateLimit: uploadLimitKBs.clamp(0, 1000000),
      );

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final rawTheme = prefs.getInt('themeMode');
    final ThemeMode mode;
    if (rawTheme != null && rawTheme >= 0 && rawTheme < ThemeMode.values.length) {
      mode = ThemeMode.values[rawTheme];
    } else {
      mode = ThemeMode.dark;
    }

    // Migrate legacy `maxConnections` key if present.
    final conn = prefs.getInt('connectionsLimit') ??
        prefs.getInt('maxConnections') ??
        50;

    final rssInterval = prefs.getInt('rssRefreshIntervalMinutes') ?? 30;

    return AppSettings(
      downloadLimitKBs: prefs.getInt('downloadLimitKBs') ?? 0,
      uploadLimitKBs: prefs.getInt('uploadLimitKBs') ?? 0,
      savePath: prefs.getString('savePath') ?? '',
      connectionsLimit: conn.clamp(5, 500),
      wifiOnly: prefs.getBool('wifiOnly') ?? false,
      forceEncrypt: prefs.getBool('forceEncrypt') ?? false,
      enableDht: prefs.getBool('enableDht') ?? true,
      enableUtp: prefs.getBool('enableUtp') ?? true,
      enableUpnp: prefs.getBool('enableUpnp') ?? true,
      seedRatioLimit: prefs.getDouble('seedRatioLimit') ?? 0,
      stopSeedOnRatioReached: prefs.getBool('stopSeedOnRatioReached') ?? false,
      themeMode: mode,
      showNotifications: prefs.getBool('showNotifications') ?? true,
      confirmOnDelete: prefs.getBool('confirmOnDelete') ?? true,
      rssRefreshIntervalMinutes: rssInterval < 0 ? 0 : rssInterval,
      rssNotifyAutoDownload: prefs.getBool('rssNotifyAutoDownload') ?? true,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('downloadLimitKBs', downloadLimitKBs);
    await prefs.setInt('uploadLimitKBs', uploadLimitKBs);
    await prefs.setString('savePath', savePath);
    await prefs.setInt('connectionsLimit', connectionsLimit);
    await prefs.setBool('wifiOnly', wifiOnly);
    await prefs.setBool('forceEncrypt', forceEncrypt);
    await prefs.setBool('enableDht', enableDht);
    await prefs.setBool('enableUtp', enableUtp);
    await prefs.setBool('enableUpnp', enableUpnp);
    await prefs.setDouble('seedRatioLimit', seedRatioLimit);
    await prefs.setBool('stopSeedOnRatioReached', stopSeedOnRatioReached);
    await prefs.setInt('themeMode', themeMode.index);
    await prefs.setBool('showNotifications', showNotifications);
    await prefs.setBool('confirmOnDelete', confirmOnDelete);
    await prefs.setInt('rssRefreshIntervalMinutes', rssRefreshIntervalMinutes);
    await prefs.setBool('rssNotifyAutoDownload', rssNotifyAutoDownload);
  }
}
