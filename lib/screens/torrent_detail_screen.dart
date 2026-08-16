import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/torrent_item.dart';
import '../providers/torrent_provider.dart';
import '../utils/formatter.dart';
import '../widgets/progress_bar.dart';

class TorrentDetailScreen extends StatefulWidget {
  final int torrentId;

  const TorrentDetailScreen({super.key, required this.torrentId});

  @override
  State<TorrentDetailScreen> createState() => _TorrentDetailScreenState();
}

class _TorrentDetailScreenState extends State<TorrentDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  Player? _player;
  VideoController? _videoController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _player?.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = context.watch<TorrentProvider>();
    final engine = provider._engine;
    final info = engine.torrents[widget.torrentId];

    if (info == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Torrent Details')),
        body: const Center(child: Text('Torrent not found')),
      );
    }

    final statusColor = info.statusColor;

    return Scaffold(
      backgroundColor: isDark ? AppColors.background : AppColors.lightBackground,
      appBar: AppBar(
        title: Text(
          info.displayName,
          style: GoogleFonts.inter(fontSize: 16, fontWeight: FontWeight.w600),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          // Play / Pause button
          if (info.appStatus == TorrentStatus.paused)
            IconButton(
              icon: const Icon(Icons.play_arrow_rounded),
              color: AppColors.seeding,
              onPressed: () => provider.resumeTorrent(widget.torrentId),
              tooltip: 'Resume',
            )
          else if (info.appStatus == TorrentStatus.downloading ||
              info.appStatus == TorrentStatus.seeding)
            IconButton(
              icon: const Icon(Icons.pause_rounded),
              color: AppColors.paused,
              onPressed: () => provider.pauseTorrent(widget.torrentId),
              tooltip: 'Pause',
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelStyle:
              GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w600),
          unselectedLabelStyle:
              GoogleFonts.inter(fontSize: 13),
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
          // ── Progress Hero ────────────────────────────────────────────
          _ProgressHero(info: info, statusColor: statusColor),

          // ── Tab Views ────────────────────────────────────────────────
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _InfoTab(info: info),
                _FilesTab(
                    torrentId: widget.torrentId, provider: provider),
                _PeersTab(info: info),
                _TrackersTab(info: info),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Progress Hero Section ─────────────────────────────────────────────────────

class _ProgressHero extends StatelessWidget {
  final TorrentInfo info;
  final Color statusColor;

  const _ProgressHero({required this.info, required this.statusColor});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Progress ring + stats
          Row(
            children: [
              // Circular progress
              SizedBox(
                width: 80,
                height: 80,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: info.progress.clamp(0.0, 1.0),
                      backgroundColor: statusColor.withOpacity(0.15),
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
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              // Stats
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StatRow('Downloaded',
                        '${info.formattedDownloaded} / ${info.formattedSize}'),
                    _StatRow('Status', info.statusLabel),
                    _StatRow('ETA', info.etaString),
                    _StatRow('Seeds', '${info.numSeeds}  Peers: ${info.numPeers}'),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // Linear progress bar
          TorrentProgressBar(
            progress: info.progress,
            color: statusColor,
            height: 6,
          ),

          const SizedBox(height: 12),

          // Speed row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _SpeedBadge(
                icon: Icons.arrow_downward_rounded,
                value: info.formattedDownloadRate,
                color: AppColors.download,
              ),
              _SpeedBadge(
                icon: Icons.arrow_upward_rounded,
                value: info.formattedUploadRate,
                color: AppColors.upload,
              ),
              _SpeedBadge(
                icon: Icons.balance_rounded,
                value: 'Ratio: ${info.ratio}',
                color: AppColors.seeding,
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: GoogleFonts.inter(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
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
          _InfoItem('Name', info.name.isEmpty ? 'Loading…' : info.name),
          _InfoItem('Size', info.formattedSize),
          _InfoItem('Downloaded', info.formattedDownloaded),
          _InfoItem('Progress', info.formattedProgress),
          _InfoItem('Status', info.statusLabel),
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
  const _InfoCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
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
                color: AppColors.accent,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const Divider(color: AppColors.border, height: 1),
          ...items.map((item) => item.build(context)),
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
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
  Player? _player;
  VideoController? _videoController;
  bool _isStreaming = false;

  @override
  void dispose() {
    _player?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.provider._engine.torrents[widget.torrentId];
    if (info == null || !info.hasMetadata) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: AppColors.accent),
            const SizedBox(height: 12),
            Text(
              'Fetching metadata…',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    final files = widget.provider.getFiles(widget.torrentId);

    if (files.isEmpty) {
      return Center(
        child: Text(
          'No files available',
          style: GoogleFonts.inter(color: AppColors.textSecondary),
        ),
      );
    }

    return Column(
      children: [
        // Video player (shown when streaming)
        if (_isStreaming && _videoController != null)
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Video(controller: _videoController!),
          ),

        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: files.length,
            separatorBuilder: (_, __) =>
                const Divider(color: AppColors.border, height: 1),
            itemBuilder: (context, index) {
              final file = files[index];
              return _FileListItem(
                file: file,
                onStream: file.isStreamable
                    ? () => _startStream(file.index)
                    : null,
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _startStream(int fileIndex) async {
    final streamInfo = widget.provider.startStream(
      widget.torrentId,
      fileIndex: fileIndex,
    );
    if (streamInfo == null) return;

    _player = Player();
    _videoController = VideoController(_player!);
    await _player!.open(Media(streamInfo.url));

    setState(() => _isStreaming = true);
  }
}

class _FileListItem extends StatelessWidget {
  final FileInfo file;
  final VoidCallback? onStream;

  const _FileListItem({required this.file, this.onStream});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : '';
    final icon = _fileIcon(ext);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: AppColors.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name.split('/').last,
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isDark
                        ? AppColors.textPrimary
                        : AppColors.lightTextPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  Formatter.formatBytes(file.size),
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (onStream != null)
            IconButton(
              icon: const Icon(Icons.play_circle_outline_rounded),
              color: AppColors.accent,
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
  const _PeersTab({required this.info});

  @override
  Widget build(BuildContext context) {
    if (info.numPeers == 0) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.people_outline_rounded,
                size: 48, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(
              'No peers connected',
              style: GoogleFonts.inter(color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Text(
        '${info.numPeers} peers connected\n${info.numSeeds} seeds',
        style: GoogleFonts.inter(
          fontSize: 16,
          color: AppColors.textPrimary,
          height: 1.8,
        ),
        textAlign: TextAlign.center,
      ),
    );
  }
}

// ── Trackers Tab ──────────────────────────────────────────────────────────────

class _TrackersTab extends StatelessWidget {
  final TorrentInfo info;
  const _TrackersTab({required this.info});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.radar_rounded,
              size: 48, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text(
            'Tracker info\n${info.numSeeds} seeds  •  ${info.numPeers} peers',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: AppColors.textSecondary,
              height: 1.8,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
