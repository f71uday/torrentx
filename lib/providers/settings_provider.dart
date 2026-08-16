import 'package:flutter/material.dart';
import '../models/app_settings.dart';
import '../core/torrent_engine.dart';

class SettingsProvider extends ChangeNotifier {
  AppSettings _settings = AppSettings();
  AppSettings get settings => _settings;
  ThemeMode get themeMode => _settings.themeMode;

  bool _loaded = false;
  bool get loaded => _loaded;

  Future<void> load() async {
    _settings = await AppSettings.load();
    _loaded = true;
    notifyListeners();
  }

  Future<void> update(AppSettings newSettings) async {
    _settings = newSettings;
    await _settings.save();

    // Apply speed limits to engine
    final engine = TorrentEngine.instance;
    if (engine.initialized) {
      engine.setDownloadLimit(
        _settings.downloadLimitKBs > 0 ? _settings.downloadLimitKBs * 1024 : 0,
      );
      engine.setUploadLimit(
        _settings.uploadLimitKBs > 0 ? _settings.uploadLimitKBs * 1024 : 0,
      );
    }

    notifyListeners();
  }

  Future<void> toggleTheme() async {
    final newMode = _settings.themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await update(_settings.copyWith(themeMode: newMode));
  }
}
