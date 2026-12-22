import 'package:flutter_test/flutter_test.dart';
import 'package:torrentx/models/rss_models.dart';
import 'package:torrentx/models/search_models.dart';
import 'package:torrentx/services/rss_service.dart';
import 'package:torrentx/services/search_service.dart';

void main() {
  group('SearchService', () {
    test('builds Torznab URI with query and apikey', () {
      const idx = SearchIndexer(
        id: '1',
        name: 'Local Jackett',
        url: 'https://indexer.example',
        apiKey: 'secret123',
        type: SearchIndexerType.torznab,
      );
      final uri = SearchService.buildSearchUri(idx, 'ubuntu linux');
      expect(uri.path, '/api');
      expect(uri.queryParameters['t'], 'search');
      expect(uri.queryParameters['q'], 'ubuntu linux');
      expect(uri.queryParameters['apikey'], 'secret123');
    });

    test('parses Torznab XML results', () {
      const xml = '''
<rss version="2.0" xmlns:torznab="http://torznab.com/schemas/2015/feed">
  <channel>
    <item>
      <title>Ubuntu 24.04 LTS Desktop</title>
      <link>https://indexer.example/dl/1.torrent</link>
      <enclosure url="https://indexer.example/dl/1.torrent" length="6144000000" type="application/x-bittorrent" />
      <torznab:attr name="seeders" value="420" />
      <torznab:attr name="peers" value="18" />
      <torznab:attr name="magneturl" value="magnet:?xt=urn:btih:0123456789abcdef0123456789abcdef01234567" />
    </item>
  </channel>
</rss>
''';
      final results = SearchService.parseTorznabXml(xml, 'TestIndexer');
      expect(results, hasLength(1));
      expect(results.first.title, 'Ubuntu 24.04 LTS Desktop');
      expect(results.first.seeders, 420);
      expect(results.first.leechers, 18);
      expect(results.first.sizeBytes, 6144000000);
      expect(results.first.magnetUri, startsWith('magnet:'));
      expect(results.first.indexerName, 'TestIndexer');
    });

    test('parses JSON indexer results including infoHash fallback', () {
      const jsonBody = '''
{
  "results": [
    {
      "title": "Blender Open Movie",
      "infoHash": "0123456789abcdef0123456789abcdef01234567",
      "size": 1073741824,
      "seeders": 99,
      "leechers": 7
    }
  ]
}
''';
      final results = SearchService.parseJsonResults(jsonBody, 'JsonIdx');
      expect(results, hasLength(1));
      expect(results.first.magnetUri,
          contains('urn:btih:0123456789abcdef0123456789abcdef01234567'));
      expect(results.first.seeders, 99);
      expect(results.first.leechers, 7);
    });
  });

  group('RssService', () {
    test('matches keyword and regex rules with include/exclude', () {
      const keywordFeed = RssFeed(
        id: 'f1',
        name: 'Linux ISOs',
        url: 'https://example.com/rss',
        includeFilter: 'ubuntu, debian',
        excludeFilter: 'beta, rc',
      );
      expect(RssService.matchesRule('Ubuntu 24.04 LTS', keywordFeed), true);
      expect(RssService.matchesRule('Ubuntu 25.04 Beta', keywordFeed), false);
      expect(RssService.matchesRule('Fedora 41', keywordFeed), false);

      const regexFeed = RssFeed(
        id: 'f2',
        name: 'Regex Feed',
        url: 'https://example.com/rss',
        includeFilter: r'ubuntu\s+\d+\.\d+',
        useRegex: true,
      );
      expect(RssService.matchesRule('Ubuntu 24.04 amd64', regexFeed), true);
      expect(RssService.matchesRule('Ubuntu daily', regexFeed), false);
    });

    test('parses RSS 2.0 and Atom XML feeds', () {
      const rssXml = '''
<rss version="2.0">
  <channel>
    <item>
      <title>Ubuntu 24.04.1 LTS</title>
      <guid>item-1</guid>
      <link>magnet:?xt=urn:btih:aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa</link>
      <enclosure url="https://example.com/ubuntu.torrent" length="2048" />
    </item>
  </channel>
</rss>
''';
      const feed = RssFeed(
        id: 'f1',
        name: 'Distros',
        url: 'https://example.com/rss.xml',
        includeFilter: 'ubuntu',
      );
      final rssItems = RssService.parseFeedXml(rssXml, feed);
      expect(rssItems, hasLength(1));
      expect(rssItems.first.matchedRule, true);
      expect(rssItems.first.magnetUri, startsWith('magnet:'));
      expect(rssItems.first.sizeBytes, 2048);

      const atomXml = '''
<feed xmlns="http://www.w3.org/2005/Atom">
  <entry>
    <id>atom-1</id>
    <title>Debian 12.8</title>
    <link href="https://example.com/debian.torrent" type="application/x-bittorrent" length="4096" />
  </entry>
</feed>
''';
      final atomItems = RssService.parseFeedXml(atomXml, feed);
      expect(atomItems, hasLength(1));
      expect(atomItems.first.title, 'Debian 12.8');
      expect(atomItems.first.torrentUrl, 'https://example.com/debian.torrent');
      expect(atomItems.first.sizeBytes, 4096);
    });
  });
}
