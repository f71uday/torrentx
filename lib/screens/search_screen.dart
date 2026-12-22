import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/search_models.dart';
import '../models/torrent_item.dart';
import '../providers/search_provider.dart';
import '../providers/torrent_provider.dart';
import '../services/search_service.dart';
import '../utils/formatter.dart';
import '../widgets/torrent_card.dart';
import 'torrent_detail_screen.dart';

enum _SearchScope { both, local, remote }

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _queryController = TextEditingController();
  _SearchScope _scope = _SearchScope.both;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return Consumer2<SearchProvider, TorrentProvider>(
      builder: (context, searchProvider, torrentProvider, _) {
        final q = _queryController.text.trim();
        final localMatches = (_scope == _SearchScope.remote || q.isEmpty)
            ? const <MapEntry<int, dynamic>>[]
            : filterAndSortTorrents(torrentProvider.torrents, query: q);
        final remoteResults = _scope == _SearchScope.local
            ? const <SearchResultItem>[]
            : (searchProvider.filterClientSide && q.isNotEmpty
                ? searchProvider.rawResults
                    .where((item) => SearchService.matchesQuery(item.title, q))
                    .toList()
                : searchProvider.rawResults);

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(
              AppStrings.search,
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            actions: [
              IconButton(
                tooltip: 'Manage Indexers',
                icon: Badge.count(
                  count: searchProvider.indexers.length,
                  isLabelVisible: searchProvider.indexers.isNotEmpty,
                  child: const Icon(Icons.dns_outlined),
                ),
                onPressed: () => _showIndexersSheet(context, searchProvider),
              ),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _queryController,
                        textInputAction: TextInputAction.search,
                        style: GoogleFonts.inter(
                            fontSize: 14, color: tx.textPrimary),
                        decoration: InputDecoration(
                          hintText: 'Search local library or configured indexers…',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: q.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _queryController.clear();
                                    searchProvider.clearResults();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _runSearch(searchProvider),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: searchProvider.isSearching ||
                              _scope == _SearchScope.local
                          ? null
                          : () => _runSearch(searchProvider),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                      ),
                      child: searchProvider.isSearching
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: cs.onPrimary,
                              ),
                            )
                          : const Icon(Icons.arrow_forward_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (final scope in _SearchScope.values) ...[
                      ChoiceChip(
                        label: Text(switch (scope) {
                          _SearchScope.both => 'All',
                          _SearchScope.local => 'Library',
                          _SearchScope.remote => 'Indexers',
                        }),
                        selected: _scope == scope,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _scope = scope),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              if (q.isEmpty && searchProvider.history.isNotEmpty)
                _buildHistorySection(context, searchProvider),
              if (searchProvider.error != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: tx.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tx.error.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    searchProvider.error!,
                    style: GoogleFonts.inter(fontSize: 12, color: tx.error),
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: _buildBody(
                  context,
                  q: q,
                  localMatches: localMatches,
                  remoteResults: remoteResults,
                  searchProvider: searchProvider,
                  torrentProvider: torrentProvider,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    SearchProvider searchProvider,
  ) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'RECENT SEARCHES',
                style: GoogleFonts.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: cs.primary,
                  letterSpacing: 1.0,
                ),
              ),
              const Spacer(),
              TextButton(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: () => searchProvider.clearHistory(),
                child: Text(
                  'Clear',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: tx.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final entry in searchProvider.history)
                InputChip(
                  label: Text(
                    entry,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _queryController.text = entry;
                    _queryController.selection = TextSelection.fromPosition(
                      TextPosition(offset: entry.length),
                    );
                    setState(() {});
                    _runSearch(searchProvider);
                  },
                  onDeleted: () => searchProvider.removeHistoryItem(entry),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBody(
    BuildContext context, {
    required String q,
    required List<MapEntry<int, dynamic>> localMatches,
    required List<SearchResultItem> remoteResults,
    required SearchProvider searchProvider,
    required TorrentProvider torrentProvider,
  }) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final categories = <String>{
      ...kDefaultCategories,
      ...torrentProvider.availableCategories,
    }.toList();

    if (localMatches.isEmpty && remoteResults.isEmpty && !searchProvider.isSearching) {
      final needsIndexer = searchProvider.indexers.isEmpty && _scope != _SearchScope.local;
      final fetchedButFiltered = _scope != _SearchScope.local &&
          searchProvider.totalFetchedCount > 0 &&
          searchProvider.filterClientSide &&
          q.isNotEmpty;
      return Center(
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
                child: Icon(Icons.search_rounded, size: 36, color: cs.primary),
              ),
              const SizedBox(height: 16),
              Text(
                fetchedButFiltered
                    ? 'No matching results for "$q"'
                    : q.isEmpty
                        ? (needsIndexer ? 'Configure an Indexer' : 'Search Torrents')
                        : 'No results found',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: tx.textPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                fetchedButFiltered
                    ? 'Indexers returned ${searchProvider.totalFetchedCount} items, but none matched your keywords. Some RSS-based endpoints ignore query filters.'
                    : needsIndexer
                        ? 'Add a Torznab or JSON indexer endpoint\n(e.g., Jackett / Prowlarr) to search remotely,\nor type to filter your local library.'
                        : 'Type a query to filter your library\nor press search to query enabled indexers.',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: tx.textSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              if (fetchedButFiltered) ...[
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: () => searchProvider.setFilterClientSide(false),
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text('Show all ${searchProvider.totalFetchedCount}'),
                ),
              ] else if (needsIndexer) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () => _showIndexersSheet(context, searchProvider),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add Indexer'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (localMatches.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'IN LIBRARY (${localMatches.length})',
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: cs.primary,
                letterSpacing: 1.0,
              ),
            ),
          ),
          for (final entry in localMatches)
            TorrentCard(
              torrentId: entry.key,
              info: torrentProvider.torrents[entry.key]!,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => TorrentDetailScreen(torrentId: entry.key),
                ),
              ),
            ),
        ],
        if (remoteResults.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      searchProvider.totalFetchedCount > remoteResults.length
                          ? 'INDEXER RESULTS (${remoteResults.length} of ${searchProvider.totalFetchedCount})'
                          : 'INDEXER RESULTS (${remoteResults.length})',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: cs.primary,
                        letterSpacing: 1.0,
                      ),
                    ),
                    const Spacer(),
                    if (q.isNotEmpty &&
                        searchProvider.totalFetchedCount > 0 &&
                        (searchProvider.totalFetchedCount >
                                remoteResults.length ||
                            !searchProvider.filterClientSide))
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => searchProvider.setFilterClientSide(
                          !searchProvider.filterClientSide,
                        ),
                        child: Text(
                          searchProvider.filterClientSide
                              ? 'Show all'
                              : 'Filter by query',
                          style: GoogleFonts.inter(fontSize: 11),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Sort:',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: tx.textSecondary,
                      ),
                    ),
                    for (final sort in SearchSort.values)
                      ChoiceChip(
                        label: Text(sort.label),
                        selected: searchProvider.sort == sort,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => searchProvider.setSort(sort),
                      ),
                  ],
                ),
              ],
            ),
          ),
          for (final item in remoteResults)
            Builder(builder: (context) {
              final target = (item.magnetUri != null && item.magnetUri!.isNotEmpty)
                  ? item.magnetUri
                  : item.torrentUrl;
              final isAdded = torrentProvider.containsMagnetOrHash(target);
              return _SearchResultCard(
                item: item,
                isAdded: isAdded,
                categories: categories,
                onAdd: item.hasDownloadTarget
                    ? () => _confirmAndAddResult(
                          context,
                          item,
                          torrentProvider,
                          isAdded: isAdded,
                        )
                    : null,
                onAddWithCategory: item.hasDownloadTarget
                    ? (category) => _confirmAndAddResult(
                          context,
                          item,
                          torrentProvider,
                          isAdded: isAdded,
                          category: category,
                        )
                    : null,
              );
            }),
        ],
      ],
    );
  }

  void _runSearch(SearchProvider provider) {
    final q = _queryController.text.trim();
    if (q.isEmpty || _scope == _SearchScope.local) return;
    provider.searchRemote(q);
  }

  Future<void> _confirmAndAddResult(
    BuildContext context,
    SearchResultItem item,
    TorrentProvider torrentProvider, {
    required bool isAdded,
    String category = 'Uncategorized',
  }) async {
    if (isAdded) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Already in Library'),
          content: Text(
            '"${item.title}" appears to already be in your library. Add it again?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Add Again'),
            ),
          ],
        ),
      );
      if (proceed != true || !context.mounted) return;
    }
    await _addSearchResult(context, item, torrentProvider, category: category);
  }

  Future<void> _addSearchResult(
    BuildContext context,
    SearchResultItem item,
    TorrentProvider torrentProvider, {
    String category = 'Uncategorized',
  }) async {
    int? id;
    if (item.magnetUri != null && item.magnetUri!.isNotEmpty) {
      id = torrentProvider.addMagnet(item.magnetUri!, category: category);
    } else if (item.torrentUrl != null && item.torrentUrl!.isNotEmpty) {
      id = await torrentProvider.addRemoteTorrentUrl(
        item.torrentUrl!,
        category: category,
      );
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          id != null
              ? 'Added "${item.title}" ($category)'
              : 'Failed to add "${item.title}"',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  void _showIndexersSheet(BuildContext context, SearchProvider provider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _IndexersSheet(provider: provider),
    );
  }
}

class _SearchResultCard extends StatelessWidget {
  final SearchResultItem item;
  final bool isAdded;
  final List<String> categories;
  final VoidCallback? onAdd;
  final ValueChanged<String>? onAddWithCategory;

  const _SearchResultCard({
    required this.item,
    required this.isAdded,
    required this.categories,
    this.onAdd,
    this.onAddWithCategory,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isAdded ? tx.seeding.withValues(alpha: 0.45) : tx.border,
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
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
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
                      _metaText(Formatter.formatBytes(item.sizeBytes), tx.textSecondary),
                    _metaText('S: ${item.seeders}', tx.seeding),
                    _metaText('L: ${item.leechers}', tx.paused),
                    if (item.publishDate != null)
                      _metaText(Formatter.formatDate(item.publishDate), tx.textSecondary),
                    _metaText(item.indexerName, cs.primary),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          if (onAddWithCategory != null && categories.isNotEmpty)
            PopupMenuButton<String>(
              tooltip: 'Add to category',
              icon: Icon(
                Icons.create_new_folder_outlined,
                size: 18,
                color: tx.textSecondary,
              ),
              onSelected: onAddWithCategory,
              itemBuilder: (_) => [
                for (final cat in categories)
                  PopupMenuItem<String>(
                    value: cat,
                    child: Text(cat),
                  ),
              ],
            ),
          IconButton.filledTonal(
            tooltip: isAdded ? 'Already in library' : 'Add torrent',
            onPressed: onAdd,
            icon: Icon(
              isAdded ? Icons.check_circle_rounded : Icons.add_rounded,
              color: isAdded ? tx.seeding : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaText(String text, Color color) => Text(
        text,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: color,
        ),
      );
}

class _IndexersSheet extends StatelessWidget {
  final SearchProvider provider;
  const _IndexersSheet({required this.provider});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      'Search Indexers',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: tx.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: () => _showEditDialog(context),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (provider.indexers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'No indexers configured yet.\nAdd a Torznab (Jackett/Prowlarr) or JSON API endpoint.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                          fontSize: 13, color: tx.textSecondary),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 320),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: provider.indexers.length,
                      itemBuilder: (context, i) {
                        final idx = provider.indexers[i];
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(idx.name,
                              style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: tx.textPrimary)),
                          subtitle: Text(
                            '${idx.type.name.toUpperCase()} • ${idx.url}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.inter(
                                fontSize: 11, color: tx.textSecondary),
                          ),
                          leading: Switch(
                            value: idx.enabled,
                            onChanged: (v) =>
                                provider.updateIndexer(idx.copyWith(enabled: v)),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                onPressed: () =>
                                    _showEditDialog(context, existing: idx),
                              ),
                              IconButton(
                                icon: Icon(Icons.delete_outline_rounded,
                                    size: 18, color: tx.error),
                                onPressed: () => provider.removeIndexer(idx.id),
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
    );
  }

  void _showEditDialog(BuildContext context, {SearchIndexer? existing}) {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final urlCtrl = TextEditingController(text: existing?.url ?? '');
    final keyCtrl = TextEditingController(text: existing?.apiKey ?? '');
    var type = existing?.type ?? SearchIndexerType.torznab;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'Add Indexer' : 'Edit Indexer'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Endpoint URL',
                    hintText: 'https://indexer.example/api',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyCtrl,
                  decoration:
                      const InputDecoration(labelText: 'API Key (optional)'),
                ),
                const SizedBox(height: 10),
                SegmentedButton<SearchIndexerType>(
                  segments: const [
                    ButtonSegment(
                      value: SearchIndexerType.torznab,
                      label: Text('Torznab XML'),
                    ),
                    ButtonSegment(
                      value: SearchIndexerType.json,
                      label: Text('JSON API'),
                    ),
                  ],
                  selected: {type},
                  onSelectionChanged: (sel) => setState(() => type = sel.first),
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
                  provider.addIndexer(SearchIndexer(
                    id: DateTime.now().microsecondsSinceEpoch.toString(),
                    name: name,
                    url: url,
                    apiKey: keyCtrl.text.trim(),
                    type: type,
                  ));
                } else {
                  provider.updateIndexer(existing.copyWith(
                    name: name,
                    url: url,
                    apiKey: keyCtrl.text.trim(),
                    type: type,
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
