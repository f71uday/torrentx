import 'package:flutter/material.dart';
import '../core/torrent_engine.dart';
import '../models/app_settings.dart';

class SettingsProvider extends ChangeNotifier {
  AppSettings _settings;
  AppSettings get settings => _settings;
  ThemeMode get themeMode => _settings.themeMode;

  bool _loaded;
  bool get loaded => _loaded;

  SettingsProvider({AppSettings? initialSettings})
      : _settings = initialSettings ?? const AppSettings(),
        _loaded = initialSettings != null;

  Future<void> load() async {
    _settings = await AppSettings.load();
    _loaded = true;
    notifyListeners();
  }

  Future<void> update(AppSettings newSettings) async {
    _settings = newSettings;
    await _settings.save();
    await TorrentEngine.instance.applySettings(_settings);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await update(_settings.copyWith(themeMode: mode));
  }
}
