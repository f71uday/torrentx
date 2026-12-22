import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/torrent_item.dart';
import '../providers/settings_provider.dart';
import '../providers/torrent_provider.dart';
import '../utils/file_actions.dart';
import '../widgets/add_torrent_sheet.dart';
import '../widgets/speed_indicator.dart';
import '../widgets/speed_limit_dialog.dart';
import '../widgets/torrent_card.dart';
import 'torrent_detail_screen.dart';

class TorrentsScreen extends StatefulWidget {
  const TorrentsScreen({super.key});

  @override
  State<TorrentsScreen> createState() => _TorrentsScreenState();
}

class _TorrentsScreenState extends State<TorrentsScreen> {
  TorrentFilter _filter = TorrentFilter.all;
  String _categoryFilter = 'All';
  TorrentSort _sort = TorrentSort.name;
  bool _sortAscending = true;
  bool _showSearch = false;
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _enterSelectionMode([int? initialId]) {
    setState(() {
      _selectionMode = true;
      _showSearch = false;
      if (initialId != null) {
        _selectedIds.add(initialId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return Consumer2<TorrentProvider, SettingsProvider>(
      builder: (context, provider, settingsProvider, _) {
        final allTorrents = provider.torrents;
        final categories = <String>['All', ...provider.availableCategories];
        final effectiveCategory =
            categories.contains(_categoryFilter) ? _categoryFilter : 'All';
        final confirmOnDelete = settingsProvider.settings.confirmOnDelete;

        final filtered = filterAndSortTorrents(
          allTorrents,
          filter: _filter,
          sort: _sort,
          ascending: _sortAscending,
          query: _searchController.text,
          category: effectiveCategory,
          categoriesById: provider.categoriesById,
        );

        final activeSelectedIds =
            _selectedIds.where((id) => allTorrents.containsKey(id)).toSet();
        final filteredIds = filtered.map((e) => e.key).toSet();
        final allFilteredSelected = filteredIds.isNotEmpty &&
            filteredIds.every(activeSelectedIds.contains);

        return Scaffold(
          appBar: _selectionMode
              ? _buildSelectionAppBar(
                  context,
                  provider: provider,
                  activeSelectedIds: activeSelectedIds,
                  filteredIds: filteredIds,
                  allFilteredSelected: allFilteredSelected,
                  confirmOnDelete: confirmOnDelete,
                )
              : AppBar(
                  title: _showSearch
                      ? TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: GoogleFonts.inter(
                              fontSize: 15, color: tx.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'Filter torrents…',
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            suffixIcon: IconButton(
                              icon: Icon(Icons.close_rounded,
                                  size: 18, color: tx.textSecondary),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _showSearch = false);
                              },
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        )
                      : Text(
                          AppStrings.appName,
                          style: GoogleFonts.inter(
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                            color: cs.primary,
                            letterSpacing: -0.5,
                          ),
                        ),
                  actions: [
                    if (!_showSearch && allTorrents.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Center(
                          child: SpeedIndicator(
                            downloadRate: provider.totalDownloadRate,
                            uploadRate: provider.totalUploadRate,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => setState(() => _showSearch = true),
                        icon: const Icon(Icons.search_rounded),
                        tooltip: 'Filter list',
                        color: tx.textSecondary,
                      ),
                      IconButton(
                        onPressed: () => _enterSelectionMode(),
                        icon: const Icon(Icons.checklist_rounded),
                        tooltip: 'Select Multiple',
                        color: tx.textSecondary,
                      ),
                    ],
                    IconButton(
                      onPressed: () => SpeedLimitDialog.show(context),
                      icon: const Icon(Icons.speed_rounded),
                      tooltip: 'Speed Limits',
                      color: tx.textSecondary,
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.sort_rounded, color: tx.textSecondary),
                      tooltip: 'Sort',
                      itemBuilder: (_) => [
                        for (final s in TorrentSort.values)
                          PopupMenuItem(
                            value: s.name,
                            child: Row(
                              children: [
                                Icon(
                                  _sort == s
                                      ? (_sortAscending
                                          ? Icons.arrow_upward_rounded
                                          : Icons.arrow_downward_rounded)
                                      : Icons.circle_outlined,
                                  size: 16,
                                  color: _sort == s
                                      ? cs.primary
                                      : tx.textSecondary,
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  s.label,
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: _sort == s
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: tx.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      onSelected: (val) {
                        final next = TorrentSort.values.firstWhere(
                          (s) => s.name == val,
                          orElse: () => TorrentSort.name,
                        );
                        setState(() {
                          if (_sort == next) {
                            _sortAscending = !_sortAscending;
                          } else {
                            _sort = next;
                            _sortAscending = next == TorrentSort.name;
                          }
                        });
                      },
                    ),
                    PopupMenuButton<String>(
                      icon:
                          Icon(Icons.more_vert_rounded, color: tx.textSecondary),
                      itemBuilder: (_) => [
                        _menuItem(context, 'Pause All', Icons.pause_rounded),
                        _menuItem(
                            context, 'Resume All', Icons.play_arrow_rounded),
                        _menuItem(context, 'Remove All Completed',
                            Icons.cleaning_services_rounded),
                      ],
                      onSelected: (val) => _handleMenuAction(val, provider),
                    ),
                  ],
                ),
          body: Column(
            children: [
              // Wi-Fi only restriction banner
              if (provider.wifiRestricted)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: tx.checking.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border:
                        Border.all(color: tx.checking.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.wifi_off_rounded,
                          size: 16, color: tx.checking),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Paused — Wi-Fi Only mode is enabled and Wi-Fi is disconnected.',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: tx.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Stats bar
              if (allTorrents.isNotEmpty) _StatsBar(provider: provider),

              // Status filter chips
              if (allTorrents.isNotEmpty)
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                    scrollDirection: Axis.horizontal,
                    itemCount: TorrentFilter.values.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final f = TorrentFilter.values[i];
                      final selected = _filter == f;
                      return ChoiceChip(
                        label: Text(f.label),
                        selected: selected,
                        onSelected: (_) => setState(() => _filter = f),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),

              // Category filter chips
              if (allTorrents.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final cat = categories[i];
                      final selected = effectiveCategory == cat;
                      return ChoiceChip(
                        avatar: cat == 'All'
                            ? null
                            : Icon(
                                Icons.label_outline_rounded,
                                size: 14,
                                color: selected ? cs.primary : tx.textSecondary,
                              ),
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _categoryFilter = cat),
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),

              // Torrent list
              Expanded(
                child: allTorrents.isEmpty
                    ? _EmptyState(onAdd: () => AddTorrentSheet.show(context))
                    : filtered.isEmpty
                        ? Center(
                            child: Text(
                              'No torrents match the current filter.',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                color: tx.textSecondary,
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 6, bottom: 100),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final entry = filtered[index];
                              final id = entry.key;
                              final info = entry.value;
                              return TorrentCard(
                                torrentId: id,
                                info: info,
                                category: provider.categoryFor(id),
                                selectionMode: _selectionMode,
                                selected: activeSelectedIds.contains(id),
                                onSelectToggle: () => _toggleSelection(id),
                                onTap: () => _openDetail(context, id),
                                onLongPress: () => _showContextMenu(
                                  context,
                                  id,
                                  info,
                                  provider,
                                  confirmOnDelete,
                                ),
                                onTogglePause: () {
                                  if (info.isPaused) {
                                    provider.resumeTorrent(id);
                                  } else {
                                    provider.pauseTorrent(id);
                                  }
                                },
                                onSwipeRemove: () {
                                  if (confirmOnDelete) {
                                    _showRemoveDialog(
                                        context, id, info, provider);
                                  } else {
                                    provider.removeTorrent(
                                      id,
                                      deleteFiles: false,
                                    );
                                  }
                                },
                              );
                            },
                          ),
              ),
            ],
          ),
          floatingActionButton: _selectionMode
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => AddTorrentSheet.show(context),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    AppStrings.addTorrent,
                    style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                  ),
                ),
        );
      },
    );
  }

  PreferredSizeWidget _buildSelectionAppBar(
    BuildContext context, {
    required TorrentProvider provider,
    required Set<int> activeSelectedIds,
    required Set<int> filteredIds,
    required bool allFilteredSelected,
    required bool confirmOnDelete,
  }) {
    final tx = context.tx;
    final hasSelection = activeSelectedIds.isNotEmpty;

    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        tooltip: 'Exit selection mode',
        onPressed: _exitSelectionMode,
      ),
      title: Text(
        '${activeSelectedIds.length} selected',
        style: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: tx.textPrimary,
        ),
      ),
      actions: [
        IconButton(
          tooltip: allFilteredSelected ? 'Clear selection' : 'Select all',
          icon: Icon(
            allFilteredSelected
                ? Icons.deselect_rounded
                : Icons.select_all_rounded,
          ),
          onPressed: () {
            setState(() {
              if (allFilteredSelected) {
                _selectedIds.removeAll(filteredIds);
              } else {
                _selectedIds.addAll(filteredIds);
              }
            });
          },
        ),
        IconButton(
          tooltip: 'Pause selected',
          icon: const Icon(Icons.pause_rounded),
          onPressed: hasSelection
              ? () {
                  provider.pauseMany(activeSelectedIds);
                  _exitSelectionMode();
                }
              : null,
        ),
        IconButton(
          tooltip: 'Resume selected',
          icon: const Icon(Icons.play_arrow_rounded),
          onPressed: hasSelection
              ? () {
                  provider.resumeMany(activeSelectedIds);
                  _exitSelectionMode();
                }
              : null,
        ),
        IconButton(
          tooltip: 'Change category',
          icon: const Icon(Icons.label_outline_rounded),
          onPressed: hasSelection
              ? () => _showBatchCategoryDialog(
                    context,
                    activeSelectedIds,
                    provider,
                  )
              : null,
        ),
        IconButton(
          tooltip: 'Remove selected',
          icon: Icon(Icons.delete_outline_rounded,
              color: hasSelection ? tx.error : null),
          onPressed: hasSelection
              ? () {
                  if (confirmOnDelete) {
                    _showBatchRemoveDialog(
                      context,
                      activeSelectedIds,
                      provider,
                    );
                  } else {
                    provider.removeMany(activeSelectedIds, deleteFiles: false);
                    _exitSelectionMode();
                  }
                }
              : null,
        ),
      ],
    );
  }

  PopupMenuItem<String> _menuItem(
      BuildContext context, String label, IconData icon) {
    final tx = context.tx;
    return PopupMenuItem(
      value: label,
      child: Row(
        children: [
          Icon(icon, size: 18, color: tx.textSecondary),
          const SizedBox(width: 10),
          Text(label,
              style: GoogleFonts.inter(fontSize: 13, color: tx.textPrimary)),
        ],
      ),
    );
  }

  void _handleMenuAction(String action, TorrentProvider provider) {
    if (action == 'Pause All') {
      provider.pauseAll();
    } else if (action == 'Resume All') {
      provider.resumeAll();
    } else if (action == 'Remove All Completed') {
      provider.removeAllCompleted();
    }
  }

  void _openDetail(BuildContext context, int id) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TorrentDetailScreen(torrentId: id),
      ),
    );
  }

  void _showContextMenu(
    BuildContext context,
    int id,
    TorrentInfo info,
    TorrentProvider provider,
    bool confirmOnDelete,
  ) {
    final isPaused = info.isPaused;
    final rawMagnet = provider.magnetUriFor(id);
    final magnetUri =
        (rawMagnet != null && rawMagnet.isNotEmpty) ? rawMagnet : null;
    final category = provider.categoryFor(id);
    final hasSavePath = info.savePath.isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _TorrentContextMenu(
        info: info,
        isPaused: isPaused,
        category: category,
        hasMagnet: magnetUri != null,
        hasSavePath: hasSavePath,
        onPauseResume: () {
          Navigator.pop(sheetContext);
          isPaused ? provider.resumeTorrent(id) : provider.pauseTorrent(id);
        },
        onRecheck: () {
          Navigator.pop(sheetContext);
          provider.recheckTorrent(id);
        },
        onChangeCategory: () {
          Navigator.pop(sheetContext);
          _showSingleCategoryDialog(context, id, category, provider);
        },
        onCopyMagnet: magnetUri == null
            ? null
            : () async {
                Navigator.pop(sheetContext);
                await FileActions.copyText(magnetUri);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Magnet link copied')),
                  );
                }
              },
        onShareMagnet: magnetUri == null
            ? null
            : () async {
                Navigator.pop(sheetContext);
                await FileActions.shareMagnet(
                  magnetUri,
                  subject: info.displayName,
                );
              },
        onOpenFolder: hasSavePath
            ? () async {
                Navigator.pop(sheetContext);
                final err = await FileActions.openFolder(info.savePath);
                if (err != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(err)),
                  );
                }
              }
            : null,
        onSelectMultiple: () {
          Navigator.pop(sheetContext);
          _enterSelectionMode(id);
        },
        onRemove: () {
          Navigator.pop(sheetContext);
          if (confirmOnDelete) {
            _showRemoveDialog(context, id, info, provider);
          } else {
            provider.removeTorrent(id, deleteFiles: false);
          }
        },
        onDetails: () {
          Navigator.pop(sheetContext);
          _openDetail(context, id);
        },
      ),
    );
  }

  Future<void> _showSingleCategoryDialog(
    BuildContext context,
    int id,
    String currentCategory,
    TorrentProvider provider,
  ) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => _CategoryPickerDialog(
        title: 'Change Category',
        availableCategories: provider.availableCategories,
        currentCategory: currentCategory,
      ),
    );
    if (chosen != null && chosen.trim().isNotEmpty) {
      provider.setCategory(id, chosen.trim());
    }
  }

  Future<void> _showBatchCategoryDialog(
    BuildContext context,
    Set<int> ids,
    TorrentProvider provider,
  ) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => _CategoryPickerDialog(
        title: 'Set Category (${ids.length})',
        availableCategories: provider.availableCategories,
        currentCategory: '',
      ),
    );
    if (chosen != null && chosen.trim().isNotEmpty) {
      provider.setCategoryForMany(ids, chosen.trim());
      if (mounted) _exitSelectionMode();
    }
  }

  void _showRemoveDialog(
    BuildContext context,
    int id,
    TorrentInfo info,
    TorrentProvider provider,
  ) {
    final tx = context.tx;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove Torrent',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w700, color: tx.textPrimary)),
        content: Text(
          'How would you like to remove "${info.displayName}"?',
          style: GoogleFonts.inter(fontSize: 14, color: tx.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel',
                style: GoogleFonts.inter(color: tx.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              provider.removeTorrent(id, deleteFiles: false);
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: tx.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              provider.removeTorrent(id, deleteFiles: true);
            },
            style: FilledButton.styleFrom(backgroundColor: tx.error),
            child: Text('Remove & Delete Files',
                style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showBatchRemoveDialog(
    BuildContext context,
    Set<int> ids,
    TorrentProvider provider,
  ) {
    final tx = context.tx;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Remove ${ids.length} Torrents',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w700, color: tx.textPrimary)),
        content: Text(
          'How would you like to remove the selected torrents?',
          style: GoogleFonts.inter(fontSize: 14, color: tx.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel',
                style: GoogleFonts.inter(color: tx.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              provider.removeMany(ids, deleteFiles: false);
              if (mounted) _exitSelectionMode();
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: tx.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              provider.removeMany(ids, deleteFiles: true);
              if (mounted) _exitSelectionMode();
            },
            style: FilledButton.styleFrom(backgroundColor: tx.error),
            child: Text('Remove & Delete Files',
                style: GoogleFonts.inter(
                    fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _CategoryPickerDialog extends StatefulWidget {
  final String title;
  final List<String> availableCategories;
  final String currentCategory;

  const _CategoryPickerDialog({
    required this.title,
    required this.availableCategories,
    required this.currentCategory,
  });

  @override
  State<_CategoryPickerDialog> createState() => _CategoryPickerDialogState();
}

class _CategoryPickerDialogState extends State<_CategoryPickerDialog> {
  final TextEditingController _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(
        widget.title,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w700,
          color: tx.textPrimary,
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final cat in widget.availableCategories)
                ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    cat == widget.currentCategory
                        ? Icons.check_circle_rounded
                        : Icons.label_outline_rounded,
                    color: cat == widget.currentCategory
                        ? cs.primary
                        : tx.textSecondary,
                    size: 20,
                  ),
                  title: Text(
                    cat,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: cat == widget.currentCategory
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: tx.textPrimary,
                    ),
                  ),
                  onTap: () => Navigator.pop(context, cat),
                ),
              const SizedBox(height: 8),
              Divider(color: tx.border, height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _customController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'Custom category…',
                        isDense: true,
                      ),
                      onSubmitted: (val) {
                        final trimmed = val.trim();
                        if (trimmed.isNotEmpty) {
                          Navigator.pop(context, trimmed);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      final trimmed = _customController.text.trim();
                      if (trimmed.isNotEmpty) {
                        Navigator.pop(context, trimmed);
                      }
                    },
                    child: const Text('Set'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.inter(color: tx.textSecondary)),
        ),
      ],
    );
  }
}

class _StatsBar extends StatelessWidget {
  final TorrentProvider provider;

  const _StatsBar({required this.provider});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tx.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            count: provider.activeCount,
            label: 'Active',
            color: tx.download,
            icon: Icons.arrow_downward_rounded,
          ),
          _VertDivider(color: tx.border),
          _StatItem(
            count: provider.seedingCount,
            label: 'Seeding',
            color: tx.seeding,
            icon: Icons.arrow_upward_rounded,
          ),
          _VertDivider(color: tx.border),
          _StatItem(
            count: provider.pausedCount,
            label: 'Paused',
            color: tx.paused,
            icon: Icons.pause_rounded,
          ),
          _VertDivider(color: tx.border),
          _StatItem(
            count: provider.torrents.length,
            label: 'Total',
            color: tx.textSecondary,
            icon: Icons.list_rounded,
          ),
        ],
      ),
    );
  }
}

class _VertDivider extends StatelessWidget {
  final Color color;
  const _VertDivider({required this.color});

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: color);
}

class _StatItem extends StatelessWidget {
  final int count;
  final String label;
  final Color color;
  final IconData icon;

  const _StatItem({
    required this.count,
    required this.label,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
            Text(
              '$count',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: color,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        Text(
          label,
          style: GoogleFonts.inter(fontSize: 10, color: tx.textSecondary),
        ),
      ],
    );
  }
}

class _TorrentContextMenu extends StatelessWidget {
  final TorrentInfo info;
  final bool isPaused;
  final String category;
  final bool hasMagnet;
  final bool hasSavePath;
  final VoidCallback onPauseResume;
  final VoidCallback onRecheck;
  final VoidCallback onChangeCategory;
  final VoidCallback? onCopyMagnet;
  final VoidCallback? onShareMagnet;
  final VoidCallback? onOpenFolder;
  final VoidCallback onSelectMultiple;
  final VoidCallback onRemove;
  final VoidCallback onDetails;

  const _TorrentContextMenu({
    required this.info,
    required this.isPaused,
    required this.category,
    required this.hasMagnet,
    required this.hasSavePath,
    required this.onPauseResume,
    required this.onRecheck,
    required this.onChangeCategory,
    this.onCopyMagnet,
    this.onShareMagnet,
    this.onOpenFolder,
    required this.onSelectMultiple,
    required this.onRemove,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(top: BorderSide(color: tx.border)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: tx.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Text(
                  info.displayName,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: tx.textPrimary,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              Divider(color: tx.border, height: 1),
              _ContextAction(
                icon:
                    isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                label: isPaused ? 'Resume' : 'Pause',
                color: isPaused ? tx.seeding : tx.paused,
                onTap: onPauseResume,
              ),
              _ContextAction(
                icon: Icons.verified_outlined,
                label: 'Recheck Integrity',
                color: tx.checking,
                onTap: onRecheck,
              ),
              _ContextAction(
                icon: Icons.label_outline_rounded,
                label: 'Change Category ($category)',
                color: cs.primary,
                onTap: onChangeCategory,
              ),
              if (hasMagnet && onCopyMagnet != null)
                _ContextAction(
                  icon: Icons.content_copy_rounded,
                  label: 'Copy Magnet',
                  color: tx.textPrimary,
                  onTap: onCopyMagnet!,
                ),
              if (hasMagnet && onShareMagnet != null)
                _ContextAction(
                  icon: Icons.share_rounded,
                  label: 'Share Magnet',
                  color: tx.textPrimary,
                  onTap: onShareMagnet!,
                ),
              if (hasSavePath && onOpenFolder != null)
                _ContextAction(
                  icon: Icons.folder_open_rounded,
                  label: 'Open Folder',
                  color: tx.textPrimary,
                  onTap: onOpenFolder!,
                ),
              _ContextAction(
                icon: Icons.checklist_rounded,
                label: 'Select Multiple',
                color: cs.primary,
                onTap: onSelectMultiple,
              ),
              _ContextAction(
                icon: Icons.info_outline_rounded,
                label: 'Details',
                color: cs.primary,
                onTap: onDetails,
              ),
              _ContextAction(
                icon: Icons.delete_outline_rounded,
                label: 'Remove',
                color: tx.error,
                onTap: onRemove,
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContextAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ContextAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        label,
        style: GoogleFonts.inter(fontWeight: FontWeight.w500, color: color),
      ),
      onTap: onTap,
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onAdd;
  const _EmptyState({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.primary.withValues(alpha: 0.12),
            ),
            child: Icon(Icons.download_rounded, size: 48, color: cs.primary),
          ),
          const SizedBox(height: 20),
          Text(
            'No Torrents Yet',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: tx.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add a magnet link or .torrent file\nto start downloading',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: tx.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text(AppStrings.addTorrent,
                style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}
