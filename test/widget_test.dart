import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:torrentx/app.dart';
import 'package:torrentx/core/torrent_engine.dart';
import 'package:torrentx/models/app_settings.dart';
import 'package:torrentx/providers/rss_provider.dart';
import 'package:torrentx/providers/search_provider.dart';
import 'package:torrentx/providers/settings_provider.dart';
import 'package:torrentx/providers/torrent_provider.dart';

void main() {
  testWidgets('TorrentXApp renders navigation and switches tabs',
      (WidgetTester tester) async {
    final settingsProvider = SettingsProvider(
      initialSettings: const AppSettings(themeMode: ThemeMode.dark),
    );
    final engine = TorrentEngine.instance;
    final torrentProvider = TorrentProvider(
      engine,
      settingsProvider,
      enablePlatformIntegrations: false,
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider),
          ChangeNotifierProvider<TorrentEngine>.value(value: engine),
          ChangeNotifierProvider<TorrentProvider>.value(value: torrentProvider),
          ChangeNotifierProvider<SearchProvider>(
              create: (_) => SearchProvider()),
          ChangeNotifierProvider<RssProvider>(
            create: (_) => RssProvider(torrentProvider),
          ),
        ],
        child: const TorrentXApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('TorrentX'), findsOneWidget);
    expect(find.text('No Torrents Yet'), findsOneWidget);

    await tester.tap(find.text('Search'));
    await tester.pumpAndSettle();
    expect(find.text('Configure an Indexer'), findsOneWidget);

    await tester.tap(find.text('RSS'));
    await tester.pumpAndSettle();
    expect(find.text('RSS Auto-Download'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Theme Mode'), findsOneWidget);
  });
}
