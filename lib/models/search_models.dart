enum SearchIndexerType { torznab, json }

class SearchIndexer {
  final String id;
  final String name;
  final String url;
  final String apiKey;
  final SearchIndexerType type;
  final bool enabled;

  const SearchIndexer({
    required this.id,
    required this.name,
    required this.url,
    this.apiKey = '',
    this.type = SearchIndexerType.torznab,
    this.enabled = true,
  });

  SearchIndexer copyWith({
    String? name,
    String? url,
    String? apiKey,
    SearchIndexerType? type,
    bool? enabled,
  }) =>
      SearchIndexer(
        id: id,
        name: name ?? this.name,
        url: url ?? this.url,
        apiKey: apiKey ?? this.apiKey,
        type: type ?? this.type,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'apiKey': apiKey,
        'type': type.name,
        'enabled': enabled,
      };

  factory SearchIndexer.fromJson(Map<String, dynamic> json) => SearchIndexer(
        id: json['id'] as String,
        name: (json['name'] as String?) ?? 'Indexer',
        url: (json['url'] as String?) ?? '',
        apiKey: (json['apiKey'] as String?) ?? '',
        type: (json['type'] as String?) == SearchIndexerType.json.name
            ? SearchIndexerType.json
            : SearchIndexerType.torznab,
        enabled: (json['enabled'] as bool?) ?? true,
      );
}

class SearchResultItem {
  final String title;
  final String? magnetUri;
  final String? torrentUrl;
  final int sizeBytes;
  final int seeders;
  final int leechers;
  final String indexerName;
  final DateTime? publishDate;
  final String? category;

  const SearchResultItem({
    required this.title,
    this.magnetUri,
    this.torrentUrl,
    this.sizeBytes = 0,
    this.seeders = 0,
    this.leechers = 0,
    required this.indexerName,
    this.publishDate,
    this.category,
  });

  bool get hasDownloadTarget =>
      (magnetUri != null && magnetUri!.isNotEmpty) ||
      (torrentUrl != null && torrentUrl!.isNotEmpty);
}
