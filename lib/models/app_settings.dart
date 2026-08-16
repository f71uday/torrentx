import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppSettings {
  // Download settings
  int downloadLimitKBs; // 0 = unlimited
  int uploadLimitKBs; // 0 = unlimited
  String savePath;
  int maxConnections;
  bool wifiOnly;

  // Seeding
  double seedRatioLimit; // 0 = no limit
  bool stopSeedOnRatioReached;

  // UI
  ThemeMode themeMode;
  bool showNotifications;
  bool confirmOnDelete;

  AppSettings({
    this.downloadLimitKBs = 0,
    this.uploadLimitKBs = 0,
    this.savePath = '',
    this.maxConnections = 200,
    this.wifiOnly = false,
    this.seedRatioLimit = 0,
    this.stopSeedOnRatioReached = false,
    this.themeMode = ThemeMode.dark,
    this.showNotifications = true,
    this.confirmOnDelete = true,
  });

  AppSettings copyWith({
    int? downloadLimitKBs,
    int? uploadLimitKBs,
    String? savePath,
    int? maxConnections,
    bool? wifiOnly,
    double? seedRatioLimit,
    bool? stopSeedOnRatioReached,
    ThemeMode? themeMode,
    bool? showNotifications,
    bool? confirmOnDelete,
  }) {
    return AppSettings(
      downloadLimitKBs: downloadLimitKBs ?? this.downloadLimitKBs,
      uploadLimitKBs: uploadLimitKBs ?? this.uploadLimitKBs,
      savePath: savePath ?? this.savePath,
      maxConnections: maxConnections ?? this.maxConnections,
      wifiOnly: wifiOnly ?? this.wifiOnly,
      seedRatioLimit: seedRatioLimit ?? this.seedRatioLimit,
      stopSeedOnRatioReached:
          stopSeedOnRatioReached ?? this.stopSeedOnRatioReached,
      themeMode: themeMode ?? this.themeMode,
      showNotifications: showNotifications ?? this.showNotifications,
      confirmOnDelete: confirmOnDelete ?? this.confirmOnDelete,
    );
  }

  static Future<AppSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AppSettings(
      downloadLimitKBs: prefs.getInt('downloadLimitKBs') ?? 0,
      uploadLimitKBs: prefs.getInt('uploadLimitKBs') ?? 0,
      savePath: prefs.getString('savePath') ?? '',
      maxConnections: prefs.getInt('maxConnections') ?? 200,
      wifiOnly: prefs.getBool('wifiOnly') ?? false,
      seedRatioLimit: prefs.getDouble('seedRatioLimit') ?? 0,
      stopSeedOnRatioReached: prefs.getBool('stopSeedOnRatioReached') ?? false,
      themeMode: ThemeMode.values[prefs.getInt('themeMode') ?? 0],
      showNotifications: prefs.getBool('showNotifications') ?? true,
      confirmOnDelete: prefs.getBool('confirmOnDelete') ?? true,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('downloadLimitKBs', downloadLimitKBs);
    await prefs.setInt('uploadLimitKBs', uploadLimitKBs);
    await prefs.setString('savePath', savePath);
    await prefs.setInt('maxConnections', maxConnections);
    await prefs.setBool('wifiOnly', wifiOnly);
    await prefs.setDouble('seedRatioLimit', seedRatioLimit);
    await prefs.setBool('stopSeedOnRatioReached', stopSeedOnRatioReached);
    await prefs.setInt('themeMode', themeMode.index);
    await prefs.setBool('showNotifications', showNotifications);
    await prefs.setBool('confirmOnDelete', confirmOnDelete);
  }
}
