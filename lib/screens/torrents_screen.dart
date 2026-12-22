import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/torrent_item.dart';
import '../providers/settings_provider.dart';
import '../providers/torrent_provider.dart';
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
  TorrentSort _sort = TorrentSort.name;
  bool _sortAscending = true;
  bool _showSearch = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return Consumer2<TorrentProvider, SettingsProvider>(
      builder: (context, provider, settingsProvider, _) {
        final allTorrents = provider.torrents;
        final filtered = filterAndSortTorrents(
          allTorrents,
          filter: _filter,
          sort: _sort,
          ascending: _sortAscending,
          query: _searchController.text,
        );

        return Scaffold(
          appBar: AppBar(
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
                            color: _sort == s ? cs.primary : tx.textSecondary,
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
                icon: Icon(Icons.more_vert_rounded, color: tx.textSecondary),
                itemBuilder: (_) => [
                  _menuItem(context, 'Pause All', Icons.pause_rounded),
                  _menuItem(context, 'Resume All', Icons.play_arrow_rounded),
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
                    border: Border.all(
                        color: tx.checking.withValues(alpha: 0.4)),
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

              // Filter chips
              if (allTorrents.isNotEmpty)
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
                              return TorrentCard(
                                torrentId: entry.key,
                                info: entry.value,
                                onTap: () => _openDetail(context, entry.key),
                                onLongPress: () => _showContextMenu(
                                  context,
                                  entry.key,
                                  entry.value,
                                  provider,
                                  settingsProvider.settings.confirmOnDelete,
                                ),
                                onTogglePause: () {
                                  if (entry.value.isPaused) {
                                    provider.resumeTorrent(entry.key);
                                  } else {
                                    provider.pauseTorrent(entry.key);
                                  }
                                },
                              );
                            },
                          ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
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

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _TorrentContextMenu(
        info: info,
        isPaused: isPaused,
        onPauseResume: () {
          Navigator.pop(context);
          isPaused ? provider.resumeTorrent(id) : provider.pauseTorrent(id);
        },
        onRecheck: () {
          Navigator.pop(context);
          provider.recheckTorrent(id);
        },
        onRemove: () {
          Navigator.pop(context);
          if (confirmOnDelete) {
            _showRemoveDialog(context, id, info, provider);
          } else {
            provider.removeTorrent(id, deleteFiles: false);
          }
        },
        onDetails: () {
          Navigator.pop(context);
          _openDetail(context, id);
        },
      ),
    );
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
      builder: (_) => AlertDialog(
        title: Text('Remove Torrent',
            style: GoogleFonts.inter(
                fontWeight: FontWeight.w700, color: tx.textPrimary)),
        content: Text(
          'How would you like to remove "${info.displayName}"?',
          style: GoogleFonts.inter(fontSize: 14, color: tx.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.inter(color: tx.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              provider.removeTorrent(id, deleteFiles: false);
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: tx.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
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
  final VoidCallback onPauseResume;
  final VoidCallback onRecheck;
  final VoidCallback onRemove;
  final VoidCallback onDetails;

  const _TorrentContextMenu({
    required this.info,
    required this.isPaused,
    required this.onPauseResume,
    required this.onRecheck,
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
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
              icon: isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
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
