import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'app.dart';
import 'core/foreground_service.dart';
import 'core/torrent_engine.dart';
import 'models/app_settings.dart';
import 'providers/settings_provider.dart';
import 'providers/torrent_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize MediaKit for video playback
  MediaKit.ensureInitialized();

  // Force portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Set system UI style
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      navigationBarColor: Color(0xFF161B22),
      navigationBarIconBrightness: Brightness.light,
    ),
  );

  // Load settings first
  final settings = await AppSettings.load();

  // Initialize foreground service
  TorrentForegroundService.init();

  // Initialize torrent engine
  final engine = TorrentEngine.instance;
  await engine.init(settings);

  runApp(
    MultiProvider(
      providers: [
        // Settings provider
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider()..load(),
        ),
        // Engine provider (direct access to engine state)
        ChangeNotifierProvider<TorrentEngine>.value(
          value: engine,
        ),
        // Torrent provider (business logic, notifications, etc.)
        ChangeNotifierProxyProvider<TorrentEngine, TorrentProvider>(
          create: (context) => TorrentProvider(engine),
          update: (context, engine, previous) =>
              previous ?? TorrentProvider(engine),
        ),
      ],
      child: const TorrentXApp(),
    ),
  );
}
