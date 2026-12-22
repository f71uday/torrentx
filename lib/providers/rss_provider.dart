import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/rss_models.dart';
import '../services/rss_service.dart';
import 'settings_provider.dart';
import 'torrent_provider.dart';

class RssProvider extends ChangeNotifier with WidgetsBindingObserver {
  static const String _feedsKey = 'rss_feeds_v1';
  static const String _seenKey = 'rss_seen_guids_v1';
  static const int _maxSeen = 2000;

  final RssService _service;
  final TorrentProvider _torrentProvider;
  final SettingsProvider? _settingsProvider;

  Timer? _pollTimer;
  int _refreshIntervalMinutes = 0;
  bool _notifyOnAutoDownload = true;
  bool _observerAttached = false;
  DateTime? _lastAutoRefreshAt;
  bool _disposed = false;

  List<RssFeed> _feeds = [];
  List<RssFeed> get feeds => List.unmodifiable(_feeds);

  List<RssFeedItem> _items = [];
  List<RssFeedItem> get items => List.unmodifiable(_items);

  Set<String> _seenGuids = {};

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  int _lastAutoAddedCount = 0;
  int get lastAutoAddedCount => _lastAutoAddedCount;

  RssProvider(
    this._torrentProvider, {
    RssService? service,
    SettingsProvider? settingsProvider,
  })  : _service = service ?? RssService(),
        _settingsProvider = settingsProvider {
    if (_settingsProvider != null) {
      _settingsProvider.addListener(_onSettingsChanged);
      _ensureObserverAttached();
      _applySettings();
    }
    _load();
  }

  void _ensureObserverAttached() {
    if (_observerAttached || _disposed) return;
    try {
      WidgetsBinding.instance.addObserver(this);
      _observerAttached = true;
    } catch (_) {
      // WidgetsBinding may be unavailable in pure unit tests.
    }
  }

  void _onSettingsChanged() {
    _applySettings();
  }

  void _applySettings() {
    final s = _settingsProvider?.settings;
    if (s == null) return;
    _notifyOnAutoDownload = s.rssNotifyAutoDownload;
    final nextInterval = s.rssRefreshIntervalMinutes;
    if (nextInterval != _refreshIntervalMinutes ||
        (nextInterval > 0 && _pollTimer == null) ||
        (nextInterval <= 0 && _pollTimer != null)) {
      _refreshIntervalMinutes = nextInterval;
      _restartPollTimer();
    }
  }

  void _restartPollTimer() {
    _pollTimer?.cancel();
    _pollTimer = null;
    if (_disposed || _refreshIntervalMinutes <= 0) return;
    _pollTimer = Timer.periodic(
      Duration(minutes: _refreshIntervalMinutes),
      (_) {
        if (_disposed) return;
        if (_feeds.any((f) => f.enabled)) {
          _lastAutoRefreshAt = DateTime.now();
          unawaited(refreshAll());
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _disposed) return;
    if (_refreshIntervalMinutes <= 0) return;
    if (!_feeds.any((f) => f.enabled)) return;
    final now = DateTime.now();
    final elapsed = _lastAutoRefreshAt == null
        ? null
        : now.difference(_lastAutoRefreshAt!);
    if (elapsed == null ||
        elapsed >= Duration(minutes: _refreshIntervalMinutes)) {
      _lastAutoRefreshAt = now;
      unawaited(refreshAll());
    }
  }

  bool isItemInLibrary(RssFeedItem item) {
    final target = item.downloadTarget;
    return target != null && _torrentProvider.containsMagnetOrHash(target);
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawFeeds = prefs.getString(_feedsKey);
      if (rawFeeds != null && rawFeeds.isNotEmpty) {
        final decoded = jsonDecode(rawFeeds) as List<dynamic>;
        _feeds = decoded
            .whereType<Map<String, dynamic>>()
            .map(RssFeed.fromJson)
            .toList();
      }
      final seen = prefs.getStringList(_seenKey);
      if (seen != null) {
        _seenGuids = seen.toSet();
      }
      if (!_disposed) notifyListeners();
    } catch (e) {
      debugPrint('Failed to load RSS state: $e');
    }
  }

  Future<void> _saveFeeds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _feedsKey,
        jsonEncode(_feeds.map((f) => f.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Failed to save RSS feeds: $e');
    }
  }

  Future<void> _saveSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _seenGuids.toList();
      final trimmed = list.length > _maxSeen
          ? list.sublist(list.length - _maxSeen)
          : list;
      _seenGuids = trimmed.toSet();
      await prefs.setStringList(_seenKey, trimmed);
    } catch (e) {
      debugPrint('Failed to save RSS seen GUIDs: $e');
    }
  }

  Future<void> addFeed(RssFeed feed) async {
    _feeds = [..._feeds, feed];
    await _saveFeeds();
    if (!_disposed) notifyListeners();
    await refreshFeed(feed.id);
  }

  Future<void> updateFeed(RssFeed updated) async {
    _feeds = [
      for (final f in _feeds) if (f.id == updated.id) updated else f,
    ];
    await _saveFeeds();
    if (!_disposed) notifyListeners();
  }

  Future<void> removeFeed(String id) async {
    _feeds = _feeds.where((f) => f.id != id).toList();
    _items = _items.where((i) => i.feedId != id).toList();
    await _saveFeeds();
    if (!_disposed) notifyListeners();
  }

  Future<void> resetSeenForFeed(String feedId) async {
    final prefix = '$feedId::';
    _seenGuids.removeWhere((g) => g.startsWith(prefix));
    _items = [
      for (final i in _items)
        if (i.feedId == feedId) i.copyWith(added: false) else i,
    ];
    await _saveSeen();
    if (!_disposed) notifyListeners();
  }

  Future<void> refreshAll() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    _lastAutoAddedCount = 0;
    _lastAutoRefreshAt = DateTime.now();
    if (!_disposed) notifyListeners();

    final enabled = _feeds.where((f) => f.enabled).toList();
    for (final feed in enabled) {
      await _refreshSingle(feed);
    }

    _items.sort((a, b) {
      final ad = a.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });

    await _saveFeeds();
    await _saveSeen();
    _isRefreshing = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> refreshFeed(String feedId) async {
    final feed = _feeds.where((f) => f.id == feedId).firstOrNull;
    if (feed == null) return;
    _isRefreshing = true;
    _lastAutoAddedCount = 0;
    if (!_disposed) notifyListeners();

    await _refreshSingle(feed);
    _items.sort((a, b) {
      final ad = a.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });

    await _saveFeeds();
    await _saveSeen();
    _isRefreshing = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> _refreshSingle(RssFeed feed) async {
    try {
      final fetched = await _service.fetchFeed(feed);
      final updatedItems = <RssFeedItem>[];

      for (final item in fetched) {
        final alreadySeen = _seenGuids.contains(item.guid);
        final inLibrary = item.downloadTarget != null &&
            _torrentProvider.containsMagnetOrHash(item.downloadTarget);
        bool added = alreadySeen || inLibrary;
        if (!alreadySeen &&
            !inLibrary &&
            feed.autoDownload &&
            item.matchedRule &&
            item.downloadTarget != null) {
          final ok = await _addTarget(
            item.downloadTarget!,
            category: feed.category,
          );
          if (ok) {
            _seenGuids.add(item.guid);
            _lastAutoAddedCount++;
            added = true;
            if (_notifyOnAutoDownload) {
              await _torrentProvider.showRssAutoDownloadNotification(
                feedName: feed.name,
                title: item.title,
              );
            }
          }
        }
        updatedItems.add(item.copyWith(added: added));
      }

      _items = [
        ..._items.where((i) => i.feedId != feed.id),
        ...updatedItems,
      ];
      _feeds = [
        for (final f in _feeds)
          if (f.id == feed.id)
            f.copyWith(
              lastRefreshedAtMs: DateTime.now().millisecondsSinceEpoch,
              clearError: true,
            )
          else
            f,
      ];
    } catch (e) {
      _feeds = [
        for (final f in _feeds)
          if (f.id == feed.id) f.copyWith(lastError: e.toString()) else f,
      ];
    }
  }

  Future<bool> addItem(RssFeedItem item) async {
    final target = item.downloadTarget;
    if (target == null) return false;
    final feed = _feeds.where((f) => f.id == item.feedId).firstOrNull;
    final category = feed?.category ?? 'Uncategorized';
    final ok = await _addTarget(target, category: category);
    if (ok) {
      _seenGuids.add(item.guid);
      _items = [
        for (final i in _items)
          if (i.guid == item.guid) i.copyWith(added: true) else i,
      ];
      await _saveSeen();
      if (!_disposed) notifyListeners();
    }
    return ok;
  }

  Future<bool> _addTarget(
    String target, {
    String category = 'Uncategorized',
  }) async {
    if (target.startsWith('magnet:')) {
      return _torrentProvider.addMagnet(target, category: category) != null;
    }
    return await _torrentProvider.addRemoteTorrentUrl(
          target,
          category: category,
        ) !=
        null;
  }

  @override
  void dispose() {
    _disposed = true;
    _pollTimer?.cancel();
    _pollTimer = null;
    _settingsProvider?.removeListener(_onSettingsChanged);
    if (_observerAttached) {
      try {
        WidgetsBinding.instance.removeObserver(this);
      } catch (_) {}
      _observerAttached = false;
    }
    super.dispose();
  }
}
