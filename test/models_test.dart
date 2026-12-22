import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:torrentx/models/app_settings.dart';
import 'package:torrentx/models/torrent_item.dart';
import 'package:torrentx/utils/formatter.dart';

TorrentInfo _makeInfo({
  required int id,
  required String name,
  TorrentState state = TorrentState.downloading,
  double progress = 0.5,
  int downloadRate = 0,
  int uploadRate = 0,
  int totalDone = 500,
  int totalWanted = 1000,
  int totalUploaded = 250,
  bool isPaused = false,
  bool isFinished = false,
}) =>
    TorrentInfo(
      id: id,
      name: name,
      savePath: '/tmp',
      errorMsg: '',
      state: state,
      progress: progress,
      downloadRate: downloadRate,
      uploadRate: uploadRate,
      totalDone: totalDone,
      totalWanted: totalWanted,
      totalUploaded: totalUploaded,
      numPeers: 5,
      numSeeds: 2,
      isPaused: isPaused,
      isFinished: isFinished,
      hasMetadata: true,
      queuePosition: 0,
    );

void main() {
  group('Formatter', () {
    test('formats bytes across units', () {
      expect(Formatter.formatBytes(0), '0 B');
      expect(Formatter.formatBytes(512), '512 B');
      expect(Formatter.formatBytes(1024), '1.00 KB');
      expect(Formatter.formatBytes(15 * 1024 * 1024), '15.0 MB');
    });

    test('formats speeds and ETA', () {
      expect(Formatter.formatSpeed(0), '0 B/s');
      expect(Formatter.formatSpeed(2048), '2.0 KB/s');
      expect(Formatter.formatEta(-1), '∞');
      expect(Formatter.formatEta(3661), '1h 1m');
      expect(Formatter.formatRatio(1.5), '1.500');
    });
  });

  group('AppSettings', () {
    test('defaults themeMode to dark when unset', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = await AppSettings.load();
      expect(settings.themeMode, ThemeMode.dark);
    });

    test('migrates legacy maxConnections and round-trips values', () async {
      SharedPreferences.setMockInitialValues({
        'maxConnections': 120,
        'themeMode': ThemeMode.light.index,
        'forceEncrypt': true,
        'enableDht': false,
      });
      final loaded = await AppSettings.load();
      expect(loaded.connectionsLimit, 120);
      expect(loaded.themeMode, ThemeMode.light);
      expect(loaded.forceEncrypt, true);
      expect(loaded.enableDht, false);

      final bt = loaded.toBtConfig();
      expect(bt.connectionsLimit, 120);
      expect(bt.forceEncrypt, true);
      expect(bt.disableDht, true);
    });
  });

  group('TorrentInfoX and filtering/sorting', () {
    test('prioritizes error and paused states correctly', () {
      final paused = _makeInfo(
        id: 1,
        name: 'Paused Torrent',
        state: TorrentState.downloading,
        isPaused: true,
      );
      expect(paused.appStatus, TorrentStatus.paused);
      expect(paused.ratio, '0.500');

      final errored = _makeInfo(
        id: 2,
        name: 'Broken Torrent',
        state: TorrentState.error,
        isPaused: true,
      );
      expect(errored.appStatus, TorrentStatus.error);
    });

    test('filters and sorts torrent map entries', () {
      final map = {
        1: _makeInfo(
          id: 1,
          name: 'Ubuntu ISO',
          totalWanted: 4000,
          progress: 0.9,
          downloadRate: 100,
        ),
        2: _makeInfo(
          id: 2,
          name: 'Alpine ISO',
          state: TorrentState.seeding,
          totalWanted: 500,
          progress: 1.0,
          uploadRate: 500,
        ),
        3: _makeInfo(
          id: 3,
          name: 'Debian ISO',
          isPaused: true,
          totalWanted: 2000,
          progress: 0.2,
        ),
      };

      final byName = filterAndSortTorrents(map, sort: TorrentSort.name);
      expect(byName.map((e) => e.key).toList(), [2, 3, 1]);

      final bySizeDesc = filterAndSortTorrents(
        map,
        sort: TorrentSort.size,
        ascending: false,
      );
      expect(bySizeDesc.map((e) => e.key).toList(), [1, 3, 2]);

      final pausedOnly =
          filterAndSortTorrents(map, filter: TorrentFilter.paused);
      expect(pausedOnly.map((e) => e.key).toList(), [3]);

      final queried = filterAndSortTorrents(map, query: 'ubuntu');
      expect(queried.map((e) => e.key).toList(), [1]);
    });

    test('SavedTorrentRecord serializes and deserializes cleanly', () {
      const record = SavedTorrentRecord(
        key: 'k1',
        magnetUri: 'magnet:?xt=urn:btih:abc',
        savePath: '/downloads',
        isPaused: true,
        addedAtMs: 123456,
        displayName: 'Test',
      );
      final restored = SavedTorrentRecord.fromJson(record.toJson());
      expect(restored.key, 'k1');
      expect(restored.magnetUri, 'magnet:?xt=urn:btih:abc');
      expect(restored.isPaused, true);
      expect(restored.displayName, 'Test');
    });
  });
}
