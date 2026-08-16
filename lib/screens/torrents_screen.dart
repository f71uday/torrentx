import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/torrent_item.dart';
import '../providers/torrent_provider.dart';
import '../providers/settings_provider.dart';
import '../utils/formatter.dart';
import '../widgets/add_torrent_sheet.dart';
import '../widgets/speed_indicator.dart';
import '../widgets/speed_limit_dialog.dart';
import 'torrent_detail_screen.dart';

class TorrentsScreen extends StatefulWidget {
  const TorrentsScreen({super.key});

  @override
  State<TorrentsScreen> createState() => _TorrentsScreenState();
}

class _TorrentsScreenState extends State<TorrentsScreen> {
  int? _selectedId;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer2<TorrentProvider, SettingsProvider>(
      builder: (context, provider, settingsProvider, _) {
        final engine = provider._engine;
        final torrents = engine.torrentList;

        return Scaffold(
          backgroundColor:
              isDark ? AppColors.background : AppColors.lightBackground,
          appBar: AppBar(
            title: Text(
              'TorrentX',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w800,
                fontSize: 22,
                color: AppColors.accent,
                letterSpacing: -0.5,
              ),
            ),
            actions: [
              // Global speed indicator in app bar
              if (torrents.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Center(
                    child: SpeedIndicator(
                      downloadRate: engine.totalDownloadRate,
                      uploadRate: engine.totalUploadRate,
                    ),
                  ),
                ),
              ],
              // Speed limit button
              IconButton(
                onPressed: () => SpeedLimitDialog.show(context),
                icon: const Icon(Icons.speed_rounded),
                tooltip: 'Speed Limits',
                color: AppColors.textSecondary,
              ),
              // Filter / sort (future)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded,
                    color: AppColors.textSecondary),
                color: isDark ? AppColors.surface : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(color: AppColors.border),
                ),
                itemBuilder: (_) => [
                  _menuItem('Pause All', Icons.pause_rounded),
                  _menuItem('Resume All', Icons.play_arrow_rounded),
                  _menuItem('Remove All Completed', Icons.cleaning_services_rounded),
                ],
                onSelected: (val) => _handleMenuAction(val, provider),
              ),
            ],
          ),
          body: Column(
            children: [
              // ── Stats Header Bar ─────────────────────────────────────
              if (torrents.isNotEmpty)
                _StatsBar(engine: engine),

              // ── Torrent List ─────────────────────────────────────────
              Expanded(
                child: torrents.isEmpty
                    ? _EmptyState(onAdd: () => AddTorrentSheet.show(context))
                    : ListView.builder(
                        padding:
                            const EdgeInsets.only(top: 8, bottom: 100),
                        itemCount: torrents.length,
                        itemBuilder: (context, index) {
                          final info = torrents[index];
                          final id = info.hashCode; // Use torrent ID properly

                          // Find actual key
                          final actualId = engine.torrents.entries
                              .firstWhere(
                                (e) => e.value == info,
                                orElse: () => MapEntry(index, info),
                              )
                              .key;

                          return _TorrentListItem(
                            torrentId: actualId,
                            info: info,
                            isSelected: _selectedId == actualId,
                            onTap: () => _openDetail(context, actualId, info),
                            onLongPress: () => _showContextMenu(
                                context, actualId, info, provider),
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
              'Add Torrent',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600),
            ),
            backgroundColor: AppColors.accent,
            foregroundColor: Colors.black,
          ),
        );
      },
    );
  }

  PopupMenuItem<String> _menuItem(String label, IconData icon) {
    return PopupMenuItem(
      value: label,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          Text(label,
              style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textPrimary)),
        ],
      ),
    );
  }

  void _handleMenuAction(String action, TorrentProvider provider) {
    final engine = provider._engine;
    if (action == 'Pause All') {
      for (final id in engine.torrents.keys) {
        provider.pauseTorrent(id);
      }
    } else if (action == 'Resume All') {
      for (final id in engine.torrents.keys) {
        provider.resumeTorrent(id);
      }
    } else if (action == 'Remove All Completed') {
      final completed = engine.torrents.entries
          .where((e) => e.value.progress >= 1.0)
          .map((e) => e.key)
          .toList();
      for (final id in completed) {
        provider.removeTorrent(id);
      }
    }
  }

  void _openDetail(BuildContext context, int id, TorrentInfo info) {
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
  ) {
    final isPaused = info.appStatus == TorrentStatus.paused;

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
        onRemove: () {
          Navigator.pop(context);
          _showRemoveDialog(context, id, info, provider);
        },
        onDetails: () {
          Navigator.pop(context);
          _openDetail(context, id, info);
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: isDark ? AppColors.surface : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        title: Text('Remove Torrent',
            style: GoogleFonts.inter(fontWeight: FontWeight.w700)),
        content: Text(
          'How would you like to remove "${info.displayName}"?',
          style: GoogleFonts.inter(fontSize: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Cancel',
                style: GoogleFonts.inter(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              provider.removeTorrent(id, deleteFiles: false);
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: AppColors.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              provider.removeTorrent(id, deleteFiles: true);
            },
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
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
  final dynamic engine;

  const _StatsBar({required this.engine});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final torrents = engine.torrentList as List<TorrentInfo>;
    final active = torrents.where((t) => t.appStatus == TorrentStatus.downloading).length;
    final seeding = torrents.where((t) => t.appStatus == TorrentStatus.seeding).length;
    final paused = torrents.where((t) => t.appStatus == TorrentStatus.paused).length;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            count: active,
            label: 'Downloading',
            color: AppColors.downloading,
            icon: Icons.arrow_downward_rounded,
          ),
          _VertDivider(),
          _StatItem(
            count: seeding,
            label: 'Seeding',
            color: AppColors.seeding,
            icon: Icons.arrow_upward_rounded,
          ),
          _VertDivider(),
          _StatItem(
            count: paused,
            label: 'Paused',
            color: AppColors.paused,
            icon: Icons.pause_rounded,
          ),
          _VertDivider(),
          _StatItem(
            count: torrents.length,
            label: 'Total',
            color: AppColors.textSecondary,
            icon: Icons.list_rounded,
          ),
        ],
      ),
    );
  }
}

class _VertDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 1,
        height: 28,
        color: AppColors.border,
      );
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
              ),
            ),
          ],
        ),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _TorrentListItem extends StatelessWidget {
  final int torrentId;
  final TorrentInfo info;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _TorrentListItem({
    required this.torrentId,
    required this.info,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final statusColor = info.statusColor;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? statusColor.withOpacity(0.5) : AppColors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(14),
        splashColor: statusColor.withOpacity(0.08),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Status dot + Name + Size
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 3, right: 8),
                    child: _AnimatedDot(color: statusColor,
                        animate: info.appStatus == TorrentStatus.downloading ||
                            info.appStatus == TorrentStatus.seeding),
                  ),
                  Expanded(
                    child: Text(
                      info.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.textPrimary
                            : AppColors.lightTextPrimary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SizeBadge(size: info.formattedSize),
                ],
              ),

              const SizedBox(height: 10),

              // Progress bar
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: info.progress.clamp(0.0, 1.0),
                  backgroundColor: statusColor.withOpacity(0.15),
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                  minHeight: 5,
                ),
              ),

              const SizedBox(height: 8),

              // Row 2: Progress % + ETA + Speeds
              Row(
                children: [
                  Text(
                    info.formattedProgress,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                    ),
                  ),
                  const SizedBox(width: 6),
                  if (info.appStatus == TorrentStatus.downloading)
                    Text(
                      'ETA ${info.etaString}',
                      style: GoogleFonts.inter(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                  if (info.appStatus == TorrentStatus.seeding)
                    Text(
                      'Ratio ${info.ratio}',
                      style: GoogleFonts.inter(
                          fontSize: 11, color: AppColors.seeding),
                    ),
                  const Spacer(),
                  SpeedIndicator(
                    downloadRate: info.downloadRate,
                    uploadRate: info.uploadRate,
                    compact: true,
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Row 3: Peers + Seeds + Status chip
              Row(
                children: [
                  Icon(Icons.people_outline_rounded,
                      size: 12, color: AppColors.textSecondary),
                  const SizedBox(width: 3),
                  Text(
                    'P: ${info.numPeers}',
                    style: GoogleFonts.inter(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.cloud_outlined,
                      size: 12, color: AppColors.textSecondary),
                  const SizedBox(width: 3),
                  Text(
                    'S: ${info.numSeeds}',
                    style: GoogleFonts.inter(
                        fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const Spacer(),
                  _StatusChip(label: info.statusLabel, color: statusColor),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnimatedDot extends StatefulWidget {
  final Color color;
  final bool animate;
  const _AnimatedDot({required this.color, required this.animate});

  @override
  State<_AnimatedDot> createState() => _AnimatedDotState();
}

class _AnimatedDotState extends State<_AnimatedDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _c;
  late Animation<double> _a;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
        vsync: this, duration: const Duration(seconds: 1))
      ..repeat(reverse: true);
    _a = Tween<double>(begin: 0.5, end: 1.0).animate(_c);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate) {
      return Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color,
        ),
      );
    }
    return AnimatedBuilder(
      animation: _a,
      builder: (_, __) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withOpacity(_a.value),
          boxShadow: [
            BoxShadow(
              color: widget.color.withOpacity(0.5 * _a.value),
              blurRadius: 4,
            ),
          ],
        ),
      ),
    );
  }
}

class _SizeBadge extends StatelessWidget {
  final String size;
  const _SizeBadge({required this.size});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.inputFill : AppColors.lightBackground,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        size,
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          fontSize: 10,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

class _TorrentContextMenu extends StatelessWidget {
  final TorrentInfo info;
  final bool isPaused;
  final VoidCallback onPauseResume;
  final VoidCallback onRemove;
  final VoidCallback onDetails;

  const _TorrentContextMenu({
    required this.info,
    required this.isPaused,
    required this.onPauseResume,
    required this.onRemove,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: const Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            // Torrent name header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Text(
                info.displayName,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.textPrimary : AppColors.lightTextPrimary,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
              ),
            ),
            const Divider(color: AppColors.border, height: 1),
            // Actions
            _ContextAction(
              icon: isPaused
                  ? Icons.play_arrow_rounded
                  : Icons.pause_rounded,
              label: isPaused ? 'Resume' : 'Pause',
              color: isPaused ? AppColors.seeding : AppColors.paused,
              onTap: onPauseResume,
            ),
            _ContextAction(
              icon: Icons.info_outline_rounded,
              label: 'Details',
              color: AppColors.accent,
              onTap: onDetails,
            ),
            _ContextAction(
              icon: Icons.delete_outline_rounded,
              label: 'Remove',
              color: AppColors.error,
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
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        label,
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w500,
          color: color,
        ),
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accent.withOpacity(0.1),
            ),
            child: const Icon(
              Icons.download_rounded,
              size: 48,
              color: AppColors.accent,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'No Torrents Yet',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add a magnet link or .torrent file\nto start downloading',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 28),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            label: Text('Add Torrent',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
