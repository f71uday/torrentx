import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/rss_models.dart';
import '../providers/rss_provider.dart';
import '../utils/formatter.dart';

class RssScreen extends StatelessWidget {
  const RssScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return Consumer<RssProvider>(
      builder: (context, provider, _) {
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
                onPressed:
                    provider.isRefreshing || provider.feeds.isEmpty
                        ? null
                        : () => provider.refreshAll(),
              ),
              IconButton(
                tooltip: 'Manage Feeds',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => _showFeedsSheet(context, provider),
              ),
              IconButton(
                tooltip: 'Add RSS Feed',
                icon: const Icon(Icons.add_rounded),
                color: cs.primary,
                onPressed: () => _showFeedDialog(context, provider),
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
                          onPressed: () => _showFeedDialog(context, provider),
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
                          _RssItemCard(
                            item: item,
                            onAdd: item.downloadTarget == null || item.added
                                ? null
                                : () async {
                                    final ok = await provider.addItem(item);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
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
                          ),
                    ],
                  ),
                ),
        );
      },
    );
  }

  void _showFeedsSheet(BuildContext context, RssProvider provider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => ListenableBuilder(
        listenable: provider,
        builder: (ctx, _) {
          final tx = ctx.tx;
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
                        onPressed: () => _showFeedDialog(ctx, provider),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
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
                          title: Text(
                            feed.name,
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: tx.textPrimary,
                            ),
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
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () => _showFeedDialog(
                                  ctx,
                                  provider,
                                  existing: feed,
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.delete_outline_rounded,
                                    size: 18, color: tx.error),
                                onPressed: () => provider.removeFeed(feed.id),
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
    RssProvider provider, {
    RssFeed? existing,
  }) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final includeCtrl =
        TextEditingController(text: existing?.includeFilter ?? '');
    final excludeCtrl =
        TextEditingController(text: existing?.excludeFilter ?? '');
    var autoDownload = existing?.autoDownload ?? false;
    var useRegex = existing?.useRegex ?? false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Add RSS Feed' : 'Edit RSS Feed'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Feed Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'RSS / Atom URL',
                    hintText: 'https://example.com/rss.xml',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: includeCtrl,
                  decoration: InputDecoration(
                    labelText: useRegex
                        ? 'Include Regex'
                        : 'Include Keywords (comma-separated)',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: excludeCtrl,
                  decoration: InputDecoration(
                    labelText: useRegex
                        ? 'Exclude Regex'
                        : 'Exclude Keywords (comma-separated)',
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Use Regular Expressions'),
                  value: useRegex,
                  onChanged: (v) => setState(() => useRegex = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Auto-download matching items'),
                  value: autoDownload,
                  onChanged: (v) => setState(() => autoDownload = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                final url = urlCtrl.text.trim();
                if (name.isEmpty || url.isEmpty) return;
                if (existing == null) {
                  provider.addFeed(RssFeed(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    name: name,
                    url: url,
                    autoDownload: autoDownload,
                    includeFilter: includeCtrl.text.trim(),
                    excludeFilter: excludeCtrl.text.trim(),
                    useRegex: useRegex,
                  ));
                } else {
                  provider.updateFeed(existing.copyWith(
                    name: name,
                    url: url,
                    autoDownload: autoDownload,
                    includeFilter: includeCtrl.text.trim(),
                    excludeFilter: excludeCtrl.text.trim(),
                    useRegex: useRegex,
                  ));
                }
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RssItemCard extends StatelessWidget {
  final RssFeedItem item;
  final VoidCallback? onAdd;

  const _RssItemCard({required this.item, this.onAdd});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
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
                  children: [
                    Text(item.feedName,
                        style: GoogleFonts.inter(
                            fontSize: 11, color: cs.primary)),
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
          if (item.added)
            Icon(Icons.check_circle_rounded, color: tx.seeding)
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
