import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/app_settings.dart';
import '../models/torrent_item.dart';
import '../providers/settings_provider.dart';
import '../providers/torrent_provider.dart';
import '../utils/formatter.dart';
import '../widgets/progress_bar.dart';
import 'video_player_screen.dart';

class TorrentDetailScreen extends StatefulWidget {
  final int torrentId;

  const TorrentDetailScreen({super.key, required this.torrentId});

  @override
  State<TorrentDetailScreen> createState() => _TorrentDetailScreenState();
}

class _TorrentDetailScreenState extends State<TorrentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final provider = context.watch<TorrentProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final info = provider.torrents[widget.torrentId];

    if (info == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Torrent Details')),
        body: Center(
          child: Text('Torrent not found',
              style: GoogleFonts.inter(color: tx.textSecondary)),
        ),
      );
    }

    final statusColor = info.statusColorFor(tx);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          info.displayName,
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            icon: Icon(
              info.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
            color: info.isPaused ? tx.seeding : tx.paused,
            tooltip: info.isPaused ? 'Resume' : 'Pause',
            onPressed: () {
              info.isPaused
                  ? provider.resumeTorrent(widget.torrentId)
                  : provider.pauseTorrent(widget.torrentId);
            },
          ),
          PopupMenuButton<String>(
            onSelected: (action) {
              if (action == 'recheck') {
                provider.recheckTorrent(widget.torrentId);
              } else if (action == 'remove') {
                _confirmRemove(context, provider, info, settings.confirmOnDelete);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'recheck',
                child: Text('Recheck Integrity'),
              ),
              PopupMenuItem(
                value: 'remove',
                child: Text('Remove', style: TextStyle(color: tx.error)),
              ),
            ],
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelStyle:
              GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          unselectedLabelStyle: GoogleFonts.inter(fontSize: 13),
          tabs: const [
            Tab(text: 'Info'),
            Tab(text: 'Files'),
            Tab(text: 'Peers'),
            Tab(text: 'Trackers'),
          ],
        ),
      ),
      body: Column(
        children: [
          _ProgressHero(info: info, statusColor: statusColor),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _InfoTab(info: info),
                _FilesTab(torrentId: widget.torrentId, provider: provider),
                _PeersTab(info: info, settings: settings, provider: provider),
                _TrackersTab(info: info, settings: settings),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _confirmRemove(
    BuildContext context,
    TorrentProvider provider,
    TorrentInfo info,
    bool confirm,
  ) {
    if (!confirm) {
      provider.removeTorrent(widget.torrentId, deleteFiles: false);
      Navigator.of(context).pop();
      return;
    }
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
              provider.removeTorrent(widget.torrentId, deleteFiles: false);
              Navigator.of(context).pop();
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: tx.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              provider.removeTorrent(widget.torrentId, deleteFiles: true);
              Navigator.of(context).pop();
            },
            style: FilledButton.styleFrom(backgroundColor: tx.error),
            child: const Text('Remove & Delete'),
          ),
        ],
      ),
    );
  }
}

class _ProgressHero extends StatelessWidget {
  final TorrentInfo info;
  final Color statusColor;

  const _ProgressHero({required this.info, required this.statusColor});

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tx.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 80,
                height: 80,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: info.progress.clamp(0.0, 1.0),
                      backgroundColor: statusColor.withValues(alpha: 0.16),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                      strokeWidth: 7,
                      strokeCap: StrokeCap.round,
                    ),
                    Text(
                      info.formattedProgress,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: statusColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatRow('Downloaded',
                        '${info.formattedDownloaded} / ${info.formattedSize}'),
                    _StatRow('Status', info.statusLabel),
                    _StatRow('ETA', info.etaString),
                    _StatRow(
                        'Seeds / Peers', '${info.numSeeds} / ${info.numPeers}'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TorrentProgressBar(
            progress: info.progress,
            color: statusColor,
            height: 6,
            animated: false,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SpeedBadge(
                icon: Icons.arrow_downward_rounded,
                value: info.formattedDownloadRate,
                color: tx.download,
              ),
              _SpeedBadge(
                icon: Icons.arrow_upward_rounded,
                value: info.formattedUploadRate,
                color: tx.upload,
              ),
              _SpeedBadge(
                icon: Icons.balance_rounded,
                value: 'Ratio ${info.ratio}',
                color: tx.seeding,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  final String label;
  final String value;
  const _StatRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text('$label: ',
              style: GoogleFonts.inter(fontSize: 12, color: tx.textSecondary)),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: tx.textPrimary,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeedBadge extends StatelessWidget {
  final IconData icon;
  final String value;
  final Color color;
  const _SpeedBadge(
      {required this.icon, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 3),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: color,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

// ── Info Tab ──────────────────────────────────────────────────────────────────

class _InfoTab extends StatelessWidget {
  final TorrentInfo info;
  const _InfoTab({required this.info});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _InfoCard(title: 'Torrent Details', items: [
          _InfoItem('Name', info.displayName),
          _InfoItem('Size', info.formattedSize),
          _InfoItem('Downloaded', info.formattedDownloaded),
          _InfoItem('Uploaded', info.formattedUploaded),
          _InfoItem('Progress', info.formattedProgress),
          _InfoItem('Status', info.statusLabel),
          _InfoItem('Queue Position', '${info.queuePosition}'),
          _InfoItem('Save Path', info.savePath.isEmpty ? '-' : info.savePath),
          if (info.errorMsg.isNotEmpty) _InfoItem('Error', info.errorMsg),
        ]),
        const SizedBox(height: 12),
        _InfoCard(title: 'Transfer', items: [
          _InfoItem('Download Rate', info.formattedDownloadRate),
          _InfoItem('Upload Rate', info.formattedUploadRate),
          _InfoItem('Ratio', info.ratio),
          _InfoItem('ETA', info.etaString),
          _InfoItem('Seeds Connected', '${info.numSeeds}'),
          _InfoItem('Peers Connected', '${info.numPeers}'),
        ]),
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final List<_InfoItem> items;
  final String? footerNote;

  const _InfoCard({
    required this.title,
    required this.items,
    this.footerNote,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tx.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: cs.primary,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Divider(color: tx.border, height: 1),
          ...items.map((item) => item.build(context)),
          if (footerNote != null) ...[
            Divider(color: tx.border, height: 1),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                footerNote!,
                style: GoogleFonts.inter(
                  fontSize: 11,
                  color: tx.textMuted,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoItem {
  final String label;
  final String value;
  const _InfoItem(this.label, this.value);

  Widget build(BuildContext context) {
    final tx = context.tx;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: GoogleFonts.inter(fontSize: 13, color: tx.textSecondary),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: tx.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Files Tab ─────────────────────────────────────────────────────────────────

class _FilesTab extends StatefulWidget {
  final int torrentId;
  final TorrentProvider provider;
  const _FilesTab({required this.torrentId, required this.provider});

  @override
  State<_FilesTab> createState() => _FilesTabState();
}

class _FilesTabState extends State<_FilesTab> {
  final Map<int, int> _priorities = {};

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final info = widget.provider.torrents[widget.torrentId];

    if (info == null || !info.hasMetadata) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(color: cs.primary),
            const SizedBox(height: 12),
            Text('Fetching metadata…',
                style: GoogleFonts.inter(color: tx.textSecondary)),
          ],
        ),
      );
    }

    final files = widget.provider.getFiles(widget.torrentId);
    if (files.isEmpty) {
      return Center(
        child: Text('No files available',
            style: GoogleFonts.inter(color: tx.textSecondary)),
      );
    }

    // Initialize default priorities (4 = normal) for any newly seen index
    for (final f in files) {
      _priorities.putIfAbsent(f.index, () => 4);
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: files.length,
      separatorBuilder: (_, __) => Divider(color: tx.border, height: 1),
      itemBuilder: (context, index) {
        final file = files[index];
        final enabled = (_priorities[file.index] ?? 4) > 0;
        return _FileListItem(
          file: file,
          enabled: enabled,
          onToggleEnabled: (value) {
            setState(() {
              _priorities[file.index] = value ? 4 : 0;
            });
            final list = files
                .map((f) => _priorities[f.index] ?? 4)
                .toList(growable: false);
            widget.provider.setFilePriorities(widget.torrentId, list);
          },
          onStream: file.isStreamable
              ? () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => VideoPlayerScreen(
                        torrentId: widget.torrentId,
                        fileIndex: file.index,
                        title: file.name.split('/').last,
                      ),
                    ),
                  )
              : null,
        );
      },
    );
  }
}

class _FileListItem extends StatelessWidget {
  final FileInfo file;
  final bool enabled;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback? onStream;

  const _FileListItem({
    required this.file,
    required this.enabled,
    required this.onToggleEnabled,
    this.onStream,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
      child: Row(
        children: [
          Checkbox(
            value: enabled,
            onChanged: (v) => onToggleEnabled(v ?? true),
            visualDensity: VisualDensity.compact,
          ),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(_fileIcon(ext), color: cs.primary, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name.split('/').last,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: enabled ? tx.textPrimary : tx.textMuted,
                    decoration: enabled ? null : TextDecoration.lineThrough,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${Formatter.formatBytes(file.size)}${enabled ? '' : ' • Skipped'}',
                  style:
                      GoogleFonts.inter(fontSize: 11, color: tx.textSecondary),
                ),
              ],
            ),
          ),
          if (onStream != null)
            IconButton(
              icon: const Icon(Icons.play_circle_outline_rounded),
              color: cs.primary,
              onPressed: onStream,
              tooltip: 'Stream',
            ),
        ],
      ),
    );
  }

  IconData _fileIcon(String ext) {
    switch (ext) {
      case 'mp4':
      case 'mkv':
      case 'avi':
      case 'mov':
      case 'webm':
        return Icons.video_file_rounded;
      case 'mp3':
      case 'flac':
      case 'aac':
      case 'm4a':
        return Icons.audio_file_rounded;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'webp':
        return Icons.image_rounded;
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.archive_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }
}

// ── Peers Tab ─────────────────────────────────────────────────────────────────

class _PeersTab extends StatelessWidget {
  final TorrentInfo info;
  final AppSettings settings;
  final TorrentProvider provider;

  const _PeersTab({
    required this.info,
    required this.settings,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final activeStreams = provider.streams.values
        .where((s) => s.torrentId == info.id)
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _InfoCard(
          title: 'Peer Summary',
          items: [
            _InfoItem('Connected Peers', '${info.numPeers}'),
            _InfoItem('Connected Seeds', '${info.numSeeds}'),
            _InfoItem('Leechers (est.)',
                '${(info.numPeers - info.numSeeds).clamp(0, info.numPeers)}'),
            _InfoItem('Download Rate', info.formattedDownloadRate),
            _InfoItem('Upload Rate', info.formattedUploadRate),
            _InfoItem('Connections Limit', '${settings.connectionsLimit}'),
            _InfoItem(
              'Encryption',
              settings.forceEncrypt ? 'Forced (MSE/PE)' : 'Preferred / Enabled',
            ),
          ],
          footerNote:
              'Per-peer IP and client tables are not exposed by libtorrent_flutter 2.0.0. Showing live aggregate session stats.',
        ),
        if (activeStreams.isNotEmpty) ...[
          const SizedBox(height: 12),
          _InfoCard(
            title: 'Active Streams',
            items: [
              for (final s in activeStreams)
                _InfoItem(
                  'Stream #${s.id}',
                  '${s.activePeers} peers • ${Formatter.formatSpeed(s.downloadRate)} • ${(s.bufferPct * 100).round()}% buffer',
                ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Trackers Tab ──────────────────────────────────────────────────────────────

class _TrackersTab extends StatelessWidget {
  final TorrentInfo info;
  final AppSettings settings;

  const _TrackersTab({required this.info, required this.settings});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _InfoCard(
          title: 'Discovery & Transport',
          items: [
            const _InfoItem('Auto Public Trackers', 'Enabled on init'),
            _InfoItem('DHT Discovery', settings.enableDht ? 'Enabled' : 'Disabled'),
            _InfoItem('uTP Transport', settings.enableUtp ? 'Enabled' : 'Disabled'),
            _InfoItem('UPnP / NAT-PMP', settings.enableUpnp ? 'Enabled' : 'Disabled'),
            _InfoItem('Has Metadata', info.hasMetadata ? 'Yes' : 'Fetching…'),
            _InfoItem('Seeds / Peers Found', '${info.numSeeds} / ${info.numPeers}'),
            if (info.errorMsg.isNotEmpty) _InfoItem('Last Error', info.errorMsg),
          ],
          footerNote:
              'Individual tracker URLs and scrape statuses are not exposed by libtorrent_flutter 2.0.0.',
        ),
      ],
    );
  }
}
