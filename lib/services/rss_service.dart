import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';
import '../models/rss_models.dart';

class RssService {
  final http.Client _client;

  RssService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<RssFeedItem>> fetchFeed(
    RssFeed feed, {
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final uri = Uri.parse(feed.url.trim());
    final response = await _client.get(uri).timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('HTTP ${response.statusCode} fetching ${feed.name}');
    }
    return parseFeedXml(response.body, feed);
  }

  /// Parses both RSS 2.0 (`<item>`) and Atom (`<entry>`) XML feeds.
  static List<RssFeedItem> parseFeedXml(String xmlBody, RssFeed feed) {
    final doc = XmlDocument.parse(xmlBody);
    final results = <RssFeedItem>[];

    // RSS 2.0 items
    final rssItems = doc.findAllElements('item');
    for (final item in rssItems) {
      final title = _textOf(item, 'title');
      if (title.isEmpty) continue;

      final link = _textOf(item, 'link');
      final guidRaw = _textOf(item, 'guid');
      final guid = guidRaw.isNotEmpty ? guidRaw : (link.isNotEmpty ? link : title);

      String? magnetUri = link.startsWith('magnet:') ? link : null;
      String? torrentUrl = (!link.startsWith('magnet:') && link.toLowerCase().contains('.torrent'))
          ? link
          : null;
      int sizeBytes = 0;

      final enclosure = item.findElements('enclosure').firstOrNull;
      if (enclosure != null) {
        final encUrl = enclosure.getAttribute('url') ?? '';
        if (encUrl.startsWith('magnet:')) {
          magnetUri ??= encUrl;
        } else if (encUrl.isNotEmpty) {
          torrentUrl ??= encUrl;
        }
        sizeBytes = int.tryParse(enclosure.getAttribute('length') ?? '') ?? 0;
      }

      // Check torznab / nyaa style attrs if present
      for (final el in item.childElements) {
        if (el.localName == 'attr') {
          final name = (el.getAttribute('name') ?? '').toLowerCase();
          final value = el.getAttribute('value') ?? '';
          if (name == 'magneturl' && value.isNotEmpty) magnetUri = value;
          if (name == 'size' && sizeBytes == 0) {
            sizeBytes = int.tryParse(value) ?? 0;
          }
        }
      }

      final pubDate = DateTime.tryParse(_textOf(item, 'pubDate'));
      final matched = matchesRule(title, feed);

      results.add(
        RssFeedItem(
          guid: '${feed.id}::$guid',
          feedId: feed.id,
          feedName: feed.name,
          title: title,
          link: link.isEmpty ? null : link,
          magnetUri: magnetUri,
          torrentUrl: torrentUrl,
          sizeBytes: sizeBytes,
          pubDate: pubDate,
          matchedRule: matched,
        ),
      );
    }

    // Atom entries (only if no RSS items found)
    if (results.isEmpty) {
      for (final entry in doc.findAllElements('entry')) {
        final title = _textOf(entry, 'title');
        if (title.isEmpty) continue;

        String? link;
        String? magnetUri;
        String? torrentUrl;
        int sizeBytes = 0;

        for (final l in entry.findElements('link')) {
          final href = l.getAttribute('href') ?? '';
          if (href.isEmpty) continue;
          link ??= href;
          if (href.startsWith('magnet:')) {
            magnetUri ??= href;
          } else if (href.toLowerCase().contains('.torrent') ||
              (l.getAttribute('type') ?? '').contains('bittorrent')) {
            torrentUrl ??= href;
            sizeBytes = int.tryParse(l.getAttribute('length') ?? '') ?? sizeBytes;
          }
        }

        final id = _textOf(entry, 'id');
        final guid = id.isNotEmpty ? id : (link ?? title);
        final updated = DateTime.tryParse(_textOf(entry, 'updated'));
        final matched = matchesRule(title, feed);

        results.add(
          RssFeedItem(
            guid: '${feed.id}::$guid',
            feedId: feed.id,
            feedName: feed.name,
            title: title,
            link: link,
            magnetUri: magnetUri,
            torrentUrl: torrentUrl,
            sizeBytes: sizeBytes,
            pubDate: updated,
            matchedRule: matched,
          ),
        );
      }
    }

    return results;
  }

  /// Evaluates include/exclude keyword or regex filters against an item title.
  static bool matchesRule(String title, RssFeed feed) {
    final include = feed.includeFilter.trim();
    final exclude = feed.excludeFilter.trim();

    if (include.isEmpty && exclude.isEmpty) return false;

    if (include.isNotEmpty) {
      if (!_matchesPattern(title, include, feed.useRegex)) return false;
    }
    if (exclude.isNotEmpty) {
      if (_matchesPattern(title, exclude, feed.useRegex)) return false;
    }
    return true;
  }

  static bool _matchesPattern(String input, String pattern, bool useRegex) {
    if (useRegex) {
      try {
        return RegExp(pattern, caseSensitive: false).hasMatch(input);
      } catch (_) {
        return false;
      }
    }
    final lower = input.toLowerCase();
    final terms = pattern
        .split(',')
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty);
    return terms.any(lower.contains);
  }

  static String _textOf(XmlElement parent, String tag) =>
      parent.findElements(tag).firstOrNull?.innerText.trim() ?? '';
}
