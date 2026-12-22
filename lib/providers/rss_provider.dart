import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/rss_models.dart';
import '../services/rss_service.dart';
import 'torrent_provider.dart';

class RssProvider extends ChangeNotifier {
  static const String _feedsKey = 'rss_feeds_v1';
  static const String _seenKey = 'rss_seen_guids_v1';
  static const int _maxSeen = 2000;

  final RssService _service;
  final TorrentProvider _torrentProvider;

  List<RssFeed> _feeds = [];
  List<RssFeed> get feeds => List.unmodifiable(_feeds);

  List<RssFeedItem> _items = [];
  List<RssFeedItem> get items => List.unmodifiable(_items);

  Set<String> _seenGuids = {};

  bool _isRefreshing = false;
  bool get isRefreshing => _isRefreshing;

  int _lastAutoAddedCount = 0;
  int get lastAutoAddedCount => _lastAutoAddedCount;

  RssProvider(this._torrentProvider, {RssService? service})
      : _service = service ?? RssService() {
    _load();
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
      notifyListeners();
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
    notifyListeners();
    await refreshFeed(feed.id);
  }

  Future<void> updateFeed(RssFeed updated) async {
    _feeds = [
      for (final f in _feeds) if (f.id == updated.id) updated else f,
    ];
    await _saveFeeds();
    notifyListeners();
  }

  Future<void> removeFeed(String id) async {
    _feeds = _feeds.where((f) => f.id != id).toList();
    _items = _items.where((i) => i.feedId != id).toList();
    await _saveFeeds();
    notifyListeners();
  }

  Future<void> refreshAll() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    _lastAutoAddedCount = 0;
    notifyListeners();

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
    notifyListeners();
  }

  Future<void> refreshFeed(String feedId) async {
    final feed = _feeds.where((f) => f.id == feedId).firstOrNull;
    if (feed == null) return;
    _isRefreshing = true;
    _lastAutoAddedCount = 0;
    notifyListeners();

    await _refreshSingle(feed);
    _items.sort((a, b) {
      final ad = a.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bd = b.pubDate ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bd.compareTo(ad);
    });

    await _saveFeeds();
    await _saveSeen();
    _isRefreshing = false;
    notifyListeners();
  }

  Future<void> _refreshSingle(RssFeed feed) async {
    try {
      final fetched = await _service.fetchFeed(feed);
      final updatedItems = <RssFeedItem>[];

      for (final item in fetched) {
        final alreadySeen = _seenGuids.contains(item.guid);
        bool added = alreadySeen;
        if (!alreadySeen &&
            feed.autoDownload &&
            item.matchedRule &&
            item.downloadTarget != null) {
          final ok = await _addTarget(item.downloadTarget!);
          if (ok) {
            _seenGuids.add(item.guid);
            _lastAutoAddedCount++;
            added = true;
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
    final ok = await _addTarget(target);
    if (ok) {
      _seenGuids.add(item.guid);
      _items = [
        for (final i in _items)
          if (i.guid == item.guid) i.copyWith(added: true) else i,
      ];
      await _saveSeen();
      notifyListeners();
    }
    return ok;
  }

  Future<bool> _addTarget(String target) async {
    if (target.startsWith('magnet:')) {
      return _torrentProvider.addMagnet(target) != null;
    }
    return await _torrentProvider.addRemoteTorrentUrl(target) != null;
  }
}
