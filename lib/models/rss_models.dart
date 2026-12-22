class RssFeed {
  final String id;
  final String name;
  final String url;
  final bool enabled;
  final bool autoDownload;
  final String includeFilter;
  final String excludeFilter;
  final bool useRegex;
  final String category;
  final int? lastRefreshedAtMs;
  final String? lastError;

  const RssFeed({
    required this.id,
    required this.name,
    required this.url,
    this.enabled = true,
    this.autoDownload = false,
    this.includeFilter = '',
    this.excludeFilter = '',
    this.useRegex = false,
    this.category = 'Uncategorized',
    this.lastRefreshedAtMs,
    this.lastError,
  });

  RssFeed copyWith({
    String? name,
    String? url,
    bool? enabled,
    bool? autoDownload,
    String? includeFilter,
    String? excludeFilter,
    bool? useRegex,
    String? category,
    int? lastRefreshedAtMs,
    String? lastError,
    bool clearError = false,
  }) =>
      RssFeed(
        id: id,
        name: name ?? this.name,
        url: url ?? this.url,
        enabled: enabled ?? this.enabled,
        autoDownload: autoDownload ?? this.autoDownload,
        includeFilter: includeFilter ?? this.includeFilter,
        excludeFilter: excludeFilter ?? this.excludeFilter,
        useRegex: useRegex ?? this.useRegex,
        category: category ?? this.category,
        lastRefreshedAtMs: lastRefreshedAtMs ?? this.lastRefreshedAtMs,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'enabled': enabled,
        'autoDownload': autoDownload,
        'includeFilter': includeFilter,
        'excludeFilter': excludeFilter,
        'useRegex': useRegex,
        'category': category,
        'lastRefreshedAtMs': lastRefreshedAtMs,
      };

  factory RssFeed.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category'] as String?;
    final category = (rawCategory != null && rawCategory.trim().isNotEmpty)
        ? rawCategory.trim()
        : 'Uncategorized';
    return RssFeed(
      id: json['id'] as String,
      name: (json['name'] as String?) ?? 'Feed',
      url: (json['url'] as String?) ?? '',
      enabled: (json['enabled'] as bool?) ?? true,
      autoDownload: (json['autoDownload'] as bool?) ?? false,
      includeFilter: (json['includeFilter'] as String?) ?? '',
      excludeFilter: (json['excludeFilter'] as String?) ?? '',
      useRegex: (json['useRegex'] as bool?) ?? false,
      category: category,
      lastRefreshedAtMs: json['lastRefreshedAtMs'] as int?,
    );
  }
}

class RssFeedItem {
  final String guid;
  final String feedId;
  final String feedName;
  final String title;
  final String? link;
  final String? magnetUri;
  final String? torrentUrl;
  final int sizeBytes;
  final DateTime? pubDate;
  final bool matchedRule;
  final bool added;

  const RssFeedItem({
    required this.guid,
    required this.feedId,
    required this.feedName,
    required this.title,
    this.link,
    this.magnetUri,
    this.torrentUrl,
    this.sizeBytes = 0,
    this.pubDate,
    this.matchedRule = false,
    this.added = false,
  });

  RssFeedItem copyWith({bool? matchedRule, bool? added}) => RssFeedItem(
        guid: guid,
        feedId: feedId,
        feedName: feedName,
        title: title,
        link: link,
        magnetUri: magnetUri,
        torrentUrl: torrentUrl,
        sizeBytes: sizeBytes,
        pubDate: pubDate,
        matchedRule: matchedRule ?? this.matchedRule,
        added: added ?? this.added,
      );

  String? get downloadTarget {
    if (magnetUri != null && magnetUri!.isNotEmpty) return magnetUri;
    if (torrentUrl != null && torrentUrl!.isNotEmpty) return torrentUrl;
    if (link != null &&
        (link!.startsWith('magnet:') || link!.toLowerCase().endsWith('.torrent'))) {
      return link;
    }
    return null;
  }
}
