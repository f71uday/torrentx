import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/search_models.dart';
import '../services/search_service.dart';

class SearchProvider extends ChangeNotifier {
  static const String _prefsKey = 'search_indexers_v1';
  final SearchService _service;

  List<SearchIndexer> _indexers = [];
  List<SearchIndexer> get indexers => List.unmodifiable(_indexers);

  List<SearchResultItem> _results = [];
  List<SearchResultItem> get results => List.unmodifiable(_results);

  bool _isSearching = false;
  bool get isSearching => _isSearching;

  String _lastQuery = '';
  String get lastQuery => _lastQuery;

  String? _error;
  String? get error => _error;

  SearchProvider({SearchService? service})
      : _service = service ?? SearchService() {
    _loadIndexers();
  }

  Future<void> _loadIndexers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _indexers = decoded
            .whereType<Map<String, dynamic>>()
            .map(SearchIndexer.fromJson)
            .toList();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('Failed to load search indexers: $e');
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
      _results = [];
      _error = null;
      notifyListeners();
      return;
    }

    final enabled = _indexers.where((i) => i.enabled).toList();
    if (enabled.isEmpty) {
      _results = [];
      _error = 'Add and enable at least one Torznab or JSON indexer.';
      notifyListeners();
      return;
    }

    _isSearching = true;
    _error = null;
    _results = [];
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

    collected.sort((a, b) => b.seeders.compareTo(a.seeders));
    _results = collected;
    _isSearching = false;
    _error = errors.isEmpty ? null : errors.join('\n');
    notifyListeners();
  }

  void clearResults() {
    _results = [];
    _lastQuery = '';
    _error = null;
    notifyListeners();
  }
}
