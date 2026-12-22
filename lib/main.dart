import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/foreground_service.dart';
import 'core/torrent_engine.dart';
import 'models/app_settings.dart';
import 'providers/rss_provider.dart';
import 'providers/search_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/torrent_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize MediaKit for video playback
  MediaKit.ensureInitialized();

  // Load settings once and share with both engine and SettingsProvider
  final settings = await AppSettings.load();

  // Initialize Android foreground service (no-op on iOS/macOS)
  TorrentForegroundService.init();

  // Initialize torrent engine
  final engine = TorrentEngine.instance;
  await engine.init(settings);

  final settingsProvider = SettingsProvider(initialSettings: settings);
  final torrentProvider = TorrentProvider(engine, settingsProvider);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<SettingsProvider>.value(value: settingsProvider),
        ChangeNotifierProvider<TorrentEngine>.value(value: engine),
        ChangeNotifierProvider<TorrentProvider>.value(value: torrentProvider),
        ChangeNotifierProvider<SearchProvider>(create: (_) => SearchProvider()),
        ChangeNotifierProvider<RssProvider>(
          lazy: false,
          create: (_) => RssProvider(
            torrentProvider,
            settingsProvider: settingsProvider,
          ),
        ),
      ],
      child: const TorrentXApp(),
    ),
  );
}
