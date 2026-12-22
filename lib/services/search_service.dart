import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../models/search_models.dart';
import '../utils/magnet_utils.dart';

class SearchService {
  final http.Client _client;

  SearchService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<SearchResultItem>> searchIndexer(
    SearchIndexer indexer,
    String query, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return [];

    final uri = buildSearchUri(indexer, trimmed);
    final response = await _client.get(uri).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode} from ${indexer.name}');
    }

    if (indexer.type == SearchIndexerType.json) {
      return parseJsonResults(response.body, indexer.name);
    }
    return parseTorznabXml(response.body, indexer.name);
  }

  static Uri buildSearchUri(SearchIndexer indexer, String query) {
    final raw = indexer.url.trim();
    final base = Uri.parse(raw);

    if (indexer.type == SearchIndexerType.torznab) {
      final params = Map<String, String>.from(base.queryParameters);
      params.putIfAbsent('t', () => 'search');
      params['q'] = query;
      if (indexer.apiKey.trim().isNotEmpty) {
        params['apikey'] = indexer.apiKey.trim();
      }
      final path = base.path.isEmpty || base.path == '/' ? '/api' : base.path;
      return base.replace(path: path, queryParameters: params);
    }

    // JSON indexer: supports `{query}` placeholder or appends `?q=...`
    if (raw.contains('{query}')) {
      return Uri.parse(
        raw
            .replaceAll('{query}', Uri.encodeQueryComponent(query))
            .replaceAll('{apikey}', Uri.encodeQueryComponent(indexer.apiKey.trim())),
      );
    }
    final params = Map<String, String>.from(base.queryParameters);
    params['q'] = query;
    if (indexer.apiKey.trim().isNotEmpty) {
      params['apikey'] = indexer.apiKey.trim();
    }
    return base.replace(queryParameters: params);
  }

  static List<SearchResultItem> parseTorznabXml(String xmlBody, String indexerName) {
    final doc = XmlDocument.parse(xmlBody);
    final items = doc.findAllElements('item');
    final results = <SearchResultItem>[];

    for (final item in items) {
      final title = _textOf(item, 'title');
      if (title.isEmpty) continue;

      final link = _textOf(item, 'link');
      String? magnetUri = link.startsWith('magnet:') ? link : null;
      String? torrentUrl =
          (!link.startsWith('magnet:') && link.toLowerCase().contains('.torrent'))
              ? link
              : null;

      final enclosure = item.findElements('enclosure').firstOrNull;
      int sizeBytes = 0;
      if (enclosure != null) {
        final encUrl = enclosure.getAttribute('url') ?? '';
        final encType = (enclosure.getAttribute('type') ?? '').toLowerCase();
        if (encUrl.startsWith('magnet:')) {
          magnetUri ??= encUrl;
        } else if (encUrl.isNotEmpty &&
            (encType.contains('bittorrent') ||
                encUrl.toLowerCase().contains('.torrent') ||
                torrentUrl == null)) {
          torrentUrl = encUrl;
        }
        sizeBytes = int.tryParse(enclosure.getAttribute('length') ?? '') ?? 0;
      }

      // Fallback to non-empty <link> if no enclosure/.torrent URL was found.
      if (torrentUrl == null &&
          magnetUri == null &&
          link.isNotEmpty &&
          !link.startsWith('magnet:')) {
        torrentUrl = link;
      }

      if (sizeBytes == 0) {
        sizeBytes = int.tryParse(_textOf(item, 'size')) ?? 0;
      }

      int seeders = 0;
      int leechers = 0;
      String? category;

      for (final attr in item.findAllElements('torznab:attr')) {
        final name = (attr.getAttribute('name') ?? '').toLowerCase();
        final value = attr.getAttribute('value') ?? '';
        if (name == 'magneturl' && value.isNotEmpty) {
          magnetUri = value;
        } else if (name == 'seeders') {
          seeders = int.tryParse(value) ?? seeders;
        } else if (name == 'peers') {
          leechers = int.tryParse(value) ?? leechers;
        } else if (name == 'leechers') {
          leechers = int.tryParse(value) ?? leechers;
        } else if (name == 'size' && sizeBytes == 0) {
          sizeBytes = int.tryParse(value) ?? 0;
        } else if (name == 'category') {
          category ??= value;
        }
      }

      // Also support unqualified `<attr>` (some indexers drop namespace prefix)
      for (final el in item.childElements) {
        if (el.localName == 'attr') {
          final name = (el.getAttribute('name') ?? '').toLowerCase();
          final value = el.getAttribute('value') ?? '';
          if (name == 'magneturl' && value.isNotEmpty) magnetUri = value;
          if (name == 'seeders') seeders = int.tryParse(value) ?? seeders;
          if (name == 'leechers' || name == 'peers') {
            leechers = int.tryParse(value) ?? leechers;
          }
          if (name == 'size' && sizeBytes == 0) {
            sizeBytes = int.tryParse(value) ?? 0;
          }
        }
      }

      if (magnetUri == null) {
        final infoHash = _textOf(item, 'infohash');
        if (infoHash.isNotEmpty) {
          magnetUri = MagnetUtils.buildMagnetFromHash(infoHash, name: title);
        }
      }

      final pubRaw = _textOf(item, 'pubDate');
      results.add(
        SearchResultItem(
          title: title,
          magnetUri: magnetUri,
          torrentUrl: torrentUrl,
          sizeBytes: sizeBytes,
          seeders: seeders,
          leechers: leechers,
          indexerName: indexerName,
          publishDate: _tryParseDate(pubRaw),
          category: category,
        ),
      );
    }

    return results;
  }

  static List<SearchResultItem> parseJsonResults(String body, String indexerName) {
    final decoded = jsonDecode(body);
    final List<dynamic> list;
    if (decoded is List) {
      list = decoded;
    } else if (decoded is Map<String, dynamic>) {
      final candidate = decoded['results'] ?? decoded['items'] ?? decoded['data'];
      list = candidate is List ? candidate : const [];
    } else {
      return const [];
    }

    final results = <SearchResultItem>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final map = raw.cast<String, dynamic>();
      final title = (map['title'] ?? map['name'] ?? '').toString().trim();
      if (title.isEmpty) continue;

      final magnet = (map['magnet'] ?? map['magnetUri'] ?? map['magnetUrl'])?.toString();
      final link = (map['link'] ?? map['torrentUrl'] ?? map['downloadUrl'])?.toString();
      final infoHash = (map['infoHash'] ?? map['info_hash'])?.toString();

      String? magnetUri = (magnet != null && magnet.isNotEmpty) ? magnet : null;
      if (magnetUri == null && infoHash != null && infoHash.length >= 32) {
        magnetUri = 'magnet:?xt=urn:btih:$infoHash&dn=${Uri.encodeComponent(title)}';
      }

      final torrentUrl = (link != null && !link.startsWith('magnet:') && link.isNotEmpty)
          ? link
          : null;
      if (magnetUri == null && link != null && link.startsWith('magnet:')) {
        magnetUri = link;
      }

      final sizeVal = map['size'] ?? map['sizeBytes'] ?? map['length'];
      final sizeBytes = sizeVal is num
          ? sizeVal.toInt()
          : int.tryParse(sizeVal?.toString() ?? '') ?? 0;

      results.add(
        SearchResultItem(
          title: title,
          magnetUri: magnetUri,
          torrentUrl: torrentUrl,
          sizeBytes: sizeBytes,
          seeders: _toInt(map['seeders'] ?? map['seeds']),
          leechers: _toInt(map['leechers'] ?? map['peers'] ?? map['leeches']),
          indexerName: indexerName,
          publishDate: _tryParseDate((map['pubDate'] ?? map['publishDate'])?.toString() ?? ''),
          category: map['category']?.toString(),
        ),
      );
    }
    return results;
  }

  /// Client-side token matching so RSS-style feeds that ignore `?q=` still filter.
  static bool matchesQuery(String title, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return true;
    final haystack = title.toLowerCase();
    final tokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    return tokens.every(haystack.contains);
  }

  static String _textOf(XmlElement parent, String tag) =>
      parent.findElements(tag).firstOrNull?.innerText.trim() ?? '';

  static int _toInt(dynamic v) {
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  static DateTime? _tryParseDate(String raw) {
    if (raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }
}
