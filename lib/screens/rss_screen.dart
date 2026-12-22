import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/rss_models.dart';
import '../models/torrent_item.dart';
import '../providers/rss_provider.dart';
import '../providers/torrent_provider.dart';
import '../services/rss_service.dart';
import '../utils/formatter.dart';

class RssScreen extends StatelessWidget {
  const RssScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return Consumer2<RssProvider, TorrentProvider>(
      builder: (context, provider, torrentProvider, _) {
        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(
              'RSS Feeds',
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh All',
                icon: provider.isRefreshing
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.primary,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded),
                onPressed: provider.isRefreshing || provider.feeds.isEmpty
                    ? null
                    : () => provider.refreshAll(),
              ),
              IconButton(
                tooltip: 'Manage Feeds',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () =>
                    _showFeedsSheet(context, provider, torrentProvider),
              ),
              IconButton(
                tooltip: 'Add RSS Feed',
                icon: const Icon(Icons.add_rounded),
                color: cs.primary,
                onPressed: () =>
                    _showFeedDialog(context, provider, torrentProvider),
              ),
            ],
          ),
          body: provider.feeds.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: cs.primary.withValues(alpha: 0.12),
                          ),
                          child: Icon(Icons.rss_feed_rounded,
                              size: 36, color: cs.primary),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'RSS Auto-Download',
                          style: GoogleFonts.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: tx.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Subscribe to RSS or Atom feeds with keyword\nor regex rules for automatic downloading.',
                          style: GoogleFonts.inter(
                            fontSize: 13,
                            color: tx.textSecondary,
                            height: 1.5,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed: () => _showFeedDialog(
                            context,
                            provider,
                            torrentProvider,
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add RSS Feed'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: provider.refreshAll,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      // Feed error banners
                      for (final feed in provider.feeds)
                        if (feed.lastError != null)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: tx.error.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: tx.error.withValues(alpha: 0.35)),
                            ),
                            child: Text(
                              '${feed.name}: ${feed.lastError}',
                              style: GoogleFonts.inter(
                                  fontSize: 12, color: tx.error),
                            ),
                          ),

                      if (provider.items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 48),
                          child: Center(
                            child: Text(
                              provider.isRefreshing
                                  ? 'Refreshing feeds…'
                                  : 'No feed items yet. Pull down or tap Refresh.',
                              style: GoogleFonts.inter(
                                  fontSize: 13, color: tx.textSecondary),
                            ),
                          ),
                        )
                      else
                        for (final item in provider.items)
                          Builder(builder: (context) {
                            final isInLibrary =
                                torrentProvider.containsMagnetOrHash(
                              item.downloadTarget,
                            );
                            return _RssItemCard(
                              item: item,
                              isInLibrary: isInLibrary,
                              onAdd: item.downloadTarget == null ||
                                      item.added ||
                                      isInLibrary
                                  ? null
                                  : () async {
                                      final ok = await provider.addItem(item);
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ok
                                                ? 'Added "${item.title}"'
                                                : 'Failed to add "${item.title}"',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      );
                                    },
                            );
                          }),
                    ],
                  ),
                ),
        );
      },
    );
  }

  void _showFeedsSheet(
    BuildContext context,
    RssProvider provider,
    TorrentProvider torrentProvider,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (ctx, _) {
          final tx = ctx.tx;
          final cs = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'Subscribed Feeds',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: tx.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () =>
                            _showFeedDialog(ctx, provider, torrentProvider),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: provider.feeds.length,
                      itemBuilder: (c, i) {
                        final feed = provider.feeds[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Switch(
                            value: feed.enabled,
                            onChanged: (v) =>
                                provider.updateFeed(feed.copyWith(enabled: v)),
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  feed.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: tx.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: cs.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  feed.category,
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: cs.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          subtitle: Text(
                            '${feed.autoDownload ? 'Auto' : 'Manual'} • ${feed.url}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                              fontSize: 11,
                              color: tx.textSecondary,
                            ),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Refresh feed',
                                icon: const Icon(Icons.refresh_rounded, size: 18),
                                onPressed: provider.isRefreshing
                                    ? null
                                    : () => provider.refreshFeed(feed.id),
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Feed actions',
                                icon: const Icon(Icons.more_vert_rounded, size: 18),
                                onSelected: (action) async {
                                  switch (action) {
                                    case 'edit':
                                      _showFeedDialog(
                                        ctx,
                                        provider,
                                        torrentProvider,
                                        existing: feed,
                                      );
                                      break;
                                    case 'reset_seen':
                                      await provider.resetSeenForFeed(feed.id);
                                      if (!ctx.mounted) return;
                                      ScaffoldMessenger.of(ctx).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Reset seen items for "${feed.name}"',
                                          ),
                                        ),
                                      );
                                      break;
                                    case 'delete':
                                      await provider.removeFeed(feed.id);
                                      break;
                                  }
                                },
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.edit_outlined, size: 18),
                                      title: Text('Edit'),
                                    ),
                                  ),
                                  const PopupMenuItem(
                                    value: 'reset_seen',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(Icons.restart_alt_rounded, size: 18),
                                      title: Text('Reset Seen'),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: Icon(
                                        Icons.delete_outline_rounded,
                                        size: 18,
                                        color: tx.error,
                                      ),
                                      title: Text(
                                        'Delete',
                                        style: TextStyle(color: tx.error),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showFeedDialog(
    BuildContext context,
    RssProvider provider,
    TorrentProvider torrentProvider, {
    RssFeed? existing,
  }) {
    final categories = <String>{
      ...kDefaultCategories,
      ...torrentProvider.availableCategories,
      if (existing != null && existing.category.isNotEmpty) existing.category,
    }.toList();

    showDialog(
      context: context,
      builder: (_) => _FeedDialog(
        provider: provider,
        categories: categories,
        existing: existing,
      ),
    );
  }
}

class _FeedDialog extends StatefulWidget {
  final RssProvider provider;
  final List<String> categories;
  final RssFeed? existing;

  const _FeedDialog({
    required this.provider,
    required this.categories,
    this.existing,
  });

  @override
  State<_FeedDialog> createState() => _FeedDialogState();
}

class _FeedDialogState extends State<_FeedDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _includeCtrl;
  late final TextEditingController _excludeCtrl;
  final TextEditingController _testTitleCtrl = TextEditingController();

  late bool _autoDownload;
  late bool _useRegex;
  late String _category;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _urlCtrl = TextEditingController(text: e?.url ?? '');
    _includeCtrl = TextEditingController(text: e?.includeFilter ?? '');
    _excludeCtrl = TextEditingController(text: e?.excludeFilter ?? '');
    _autoDownload = e?.autoDownload ?? false;
    _useRegex = e?.useRegex ?? false;
    _category = (e != null && e.category.isNotEmpty)
        ? e.category
        : 'Uncategorized';
    if (!widget.categories.contains(_category)) {
      _category = widget.categories.firstOrNull ?? 'Uncategorized';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _includeCtrl.dispose();
    _excludeCtrl.dispose();
    _testTitleCtrl.dispose();
    super.dispose();
  }

  bool _isValidRegex(String pattern) {
    final trimmed = pattern.trim();
    if (!_useRegex || trimmed.isEmpty) return true;
    try {
      RegExp(trimmed, caseSensitive: false);
      return true;
    } on FormatException {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final existing = widget.existing;
    final includeText = _includeCtrl.text.trim();
    final excludeText = _excludeCtrl.text.trim();
    final includeInvalid = !_isValidRegex(includeText);
    final excludeInvalid = !_isValidRegex(excludeText);

    final previewFeed = RssFeed(
      id: existing?.id ?? 'preview',
      name: _nameCtrl.text.trim(),
      url: _urlCtrl.text.trim(),
      includeFilter: includeText,
      excludeFilter: excludeText,
      useRegex: _useRegex,
      category: _category,
    );

    final testTitle = _testTitleCtrl.text.trim();
    final sampleMatch =
        testTitle.isEmpty ? null : RssService.matchesRule(testTitle, previewFeed);

    final existingItems = existing == null
        ? const <RssFeedItem>[]
        : widget.provider.items
            .where((i) => i.feedId == existing.id)
            .toList();
    final matchedCount = existingItems
        .where((i) => RssService.matchesRule(i.title, previewFeed))
        .length;

    return AlertDialog(
      title: Text(existing == null ? 'Add RSS Feed' : 'Edit RSS Feed'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Feed Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _urlCtrl,
              decoration: const InputDecoration(
                labelText: 'RSS / Atom URL',
                hintText: 'https://example.com/rss.xml',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final cat in widget.categories)
                  DropdownMenuItem<String>(
                    value: cat,
                    child: Text(cat),
                  ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _category = val);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _includeCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _useRegex
                    ? 'Include Regex'
                    : 'Include Keywords (comma-separated)',
                errorText: includeInvalid ? 'Invalid regex pattern' : null,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _excludeCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _useRegex
                    ? 'Exclude Regex'
                    : 'Exclude Keywords (comma-separated)',
                errorText: excludeInvalid ? 'Invalid regex pattern' : null,
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Use Regular Expressions'),
              value: _useRegex,
              onChanged: (v) => setState(() => _useRegex = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Auto-download matching items'),
              value: _autoDownload,
              onChanged: (v) => setState(() => _autoDownload = v),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: tx.surfaceVariant.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: tx.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Rule Test Preview',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: tx.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _testTitleCtrl,
                    onChanged: (_) => setState(() {}),
                    style: GoogleFonts.inter(fontSize: 12),
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Test Title',
                      hintText: 'Paste a sample release title…',
                    ),
                  ),
                  if (sampleMatch != null) ...[
                    const SizedBox(height: 8),
                    _MatchBadge(matched: sampleMatch),
                  ],
                  if (existingItems.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Matches $matchedCount of ${existingItems.length} fetched items',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tx.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final item in existingItems.take(5))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  fontSize: 11,
                                  color: tx.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            _MatchBadge(
                              matched: RssService.matchesRule(
                                item.title,
                                previewFeed,
                              ),
                              compact: true,
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameCtrl.text.trim();
            final url = _urlCtrl.text.trim();
            if (name.isEmpty || url.isEmpty) return;
            if (existing == null) {
              widget.provider.addFeed(RssFeed(
                id: DateTime.now().microsecondsSinceEpoch.toString(),
                name: name,
                url: url,
                autoDownload: _autoDownload,
                includeFilter: _includeCtrl.text.trim(),
                excludeFilter: _excludeCtrl.text.trim(),
                useRegex: _useRegex,
                category: _category,
              ));
            } else {
              widget.provider.updateFeed(existing.copyWith(
                name: name,
                url: url,
                autoDownload: _autoDownload,
                includeFilter: _includeCtrl.text.trim(),
                excludeFilter: _excludeCtrl.text.trim(),
                useRegex: _useRegex,
                category: _category,
              ));
            }
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _MatchBadge extends StatelessWidget {
  final bool matched;
  final bool compact;

  const _MatchBadge({required this.matched, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final color = matched ? tx.seeding : tx.textSecondary;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            matched ? Icons.check_circle_outline_rounded : Icons.cancel_outlined,
            size: compact ? 12 : 14,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            matched ? 'Match' : 'No Match',
            style: GoogleFonts.inter(
              fontSize: compact ? 10 : 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _RssItemCard extends StatelessWidget {
  final RssFeedItem item;
  final bool isInLibrary;
  final VoidCallback? onAdd;

  const _RssItemCard({
    required this.item,
    required this.isInLibrary,
    this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final isAdded = item.added || isInLibrary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: item.matchedRule ? tx.seeding.withValues(alpha: 0.5) : tx.border,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tx.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(item.feedName,
                        style: GoogleFonts.inter(
                            fontSize: 11, color: cs.primary)),
                    if (isAdded)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tx.seeding.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: tx.seeding.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          'Added',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: tx.seeding,
                          ),
                        ),
                      ),
                    if (item.sizeBytes > 0)
                      Text(Formatter.formatBytes(item.sizeBytes),
                          style: GoogleFonts.inter(
                              fontSize: 11, color: tx.textSecondary)),
                    if (item.pubDate != null)
                      Text(Formatter.formatDate(item.pubDate),
                          style: GoogleFonts.inter(
                              fontSize: 11, color: tx.textSecondary)),
                    if (item.matchedRule)
                      Text('Rule Match',
                          style: GoogleFonts.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: tx.seeding)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isAdded)
            Tooltip(
              message: 'Added to library',
              child: Icon(Icons.check_circle_rounded, color: tx.seeding),
            )
          else
            IconButton.filledTonal(
              tooltip: 'Add torrent',
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
    );
  }
}
