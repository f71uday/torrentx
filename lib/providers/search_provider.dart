import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/search_models.dart';
import '../services/search_service.dart';

enum SearchSort { seeders, size, date }

extension SearchSortX on SearchSort {
  String get label {
    switch (this) {
      case SearchSort.seeders:
        return 'Seeders';
      case SearchSort.size:
        return 'Size';
      case SearchSort.date:
        return 'Date';
    }
  }
}

class SearchProvider extends ChangeNotifier {
  static const String _prefsKey = 'search_indexers_v1';
  static const String _historyKey = 'search_history_v1';
  static const int _maxHistory = 10;
  final SearchService _service;

  List<SearchIndexer> _indexers = [];
  List<SearchIndexer> get indexers => List.unmodifiable(_indexers);

  List<SearchResultItem> _rawResults = [];
  List<SearchResultItem> get rawResults => List.unmodifiable(_rawResults);

  bool _filterClientSide = true;
  bool get filterClientSide => _filterClientSide;

  int get totalFetchedCount => _rawResults.length;

  List<SearchResultItem> get results {
    if (!_filterClientSide || _lastQuery.isEmpty) {
      return List.unmodifiable(_rawResults);
    }
    return List.unmodifiable(
      _rawResults
          .where((item) => SearchService.matchesQuery(item.title, _lastQuery))
          .toList(),
    );
  }

  List<String> _history = [];
  List<String> get history => List.unmodifiable(_history);

  SearchSort _sort = SearchSort.seeders;
  SearchSort get sort => _sort;

  bool _isSearching = false;
  bool get isSearching => _isSearching;

  String _lastQuery = '';
  String get lastQuery => _lastQuery;

  String? _error;
  String? get error => _error;

  SearchProvider({SearchService? service})
      : _service = service ?? SearchService() {
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      bool changed = false;
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _indexers = decoded
            .whereType<Map<String, dynamic>>()
            .map(SearchIndexer.fromJson)
            .toList();
        changed = true;
      }
      final savedHistory = prefs.getStringList(_historyKey);
      if (savedHistory != null) {
        _history = savedHistory.take(_maxHistory).toList();
        changed = true;
      }
      if (changed) notifyListeners();
    } catch (e) {
      debugPrint('Failed to load search state: $e');
    }
  }

  Future<void> _saveIndexers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_indexers.map((e) => e.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Failed to save search indexers: $e');
    }
  }

  Future<void> _saveHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_historyKey, _history);
    } catch (e) {
      debugPrint('Failed to save search history: $e');
    }
  }

  Future<void> _recordHistory(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final lower = trimmed.toLowerCase();
    _history = [
      trimmed,
      ..._history.where((h) => h.toLowerCase() != lower),
    ];
    if (_history.length > _maxHistory) {
      _history = _history.sublist(0, _maxHistory);
    }
    await _saveHistory();
  }

  Future<void> removeHistoryItem(String query) async {
    _history = _history.where((h) => h != query).toList();
    await _saveHistory();
    notifyListeners();
  }

  Future<void> clearHistory() async {
    _history = [];
    await _saveHistory();
    notifyListeners();
  }

  void setSort(SearchSort sort) {
    if (_sort == sort) return;
    _sort = sort;
    _sortResults(_rawResults);
    notifyListeners();
  }

  void setFilterClientSide(bool enabled) {
    if (_filterClientSide == enabled) return;
    _filterClientSide = enabled;
    notifyListeners();
  }

  void _sortResults(List<SearchResultItem> list) {
    switch (_sort) {
      case SearchSort.seeders:
        list.sort((a, b) => b.seeders.compareTo(a.seeders));
        break;
      case SearchSort.size:
        list.sort((a, b) => b.sizeBytes.compareTo(a.sizeBytes));
        break;
      case SearchSort.date:
        list.sort((a, b) {
          final ad = a.publishDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bd = b.publishDate ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bd.compareTo(ad);
        });
        break;
    }
  }

  Future<void> addIndexer(SearchIndexer indexer) async {
    _indexers = [..._indexers, indexer];
    await _saveIndexers();
    notifyListeners();
  }

  Future<void> updateIndexer(SearchIndexer updated) async {
    _indexers = [
      for (final i in _indexers) if (i.id == updated.id) updated else i,
    ];
    await _saveIndexers();
    notifyListeners();
  }

  Future<void> removeIndexer(String id) async {
    _indexers = _indexers.where((i) => i.id != id).toList();
    await _saveIndexers();
    notifyListeners();
  }

  Future<void> searchRemote(String query) async {
    final trimmed = query.trim();
    _lastQuery = trimmed;
    if (trimmed.isEmpty) {
      _rawResults = [];
      _error = null;
      notifyListeners();
      return;
    }

    await _recordHistory(trimmed);

    final enabled = _indexers.where((i) => i.enabled).toList();
    if (enabled.isEmpty) {
      _rawResults = [];
      _error = 'Add and enable at least one Torznab or JSON indexer.';
      notifyListeners();
      return;
    }

    _isSearching = true;
    _filterClientSide = true;
    _error = null;
    _rawResults = [];
    notifyListeners();

    final collected = <SearchResultItem>[];
    final errors = <String>[];

    await Future.wait(enabled.map((indexer) async {
      try {
        final items = await _service.searchIndexer(indexer, trimmed);
        collected.addAll(items);
      } catch (e) {
        errors.add('${indexer.name}: $e');
      }
    }));

    _sortResults(collected);
    _rawResults = collected;
    _isSearching = false;
    _error = errors.isEmpty ? null : errors.join('\n');
    notifyListeners();
  }

  void clearResults() {
    _rawResults = [];
    _lastQuery = '';
    _filterClientSide = true;
    _error = null;
    notifyListeners();
  }
}
