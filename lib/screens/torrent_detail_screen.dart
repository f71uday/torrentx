import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../models/app_settings.dart';
import '../models/torrent_item.dart';
import '../providers/settings_provider.dart';
import '../providers/torrent_provider.dart';
import '../utils/file_actions.dart';
import '../utils/formatter.dart';
import '../widgets/progress_bar.dart';
import 'video_player_screen.dart';

String _joinFilePath(String savePath, String fileName) {
  final sep = Platform.pathSeparator;
  final cleanBase = savePath.replaceAll(RegExp(r'[/\\]+$'), '');
  final cleanRel =
      fileName.replaceAll(RegExp(r'^[/\\]+'), '').replaceAll(RegExp(r'[/\\]'), sep);
  if (cleanBase.isEmpty) return cleanRel;
  if (cleanRel.isEmpty) return cleanBase;
  return '$cleanBase$sep$cleanRel';
}

bool _fileExistsSafe(String path) {
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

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
                _confirmRemove(
                    context, provider, info, settings.confirmOnDelete);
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
                _InfoTab(
                  torrentId: widget.torrentId,
                  info: info,
                  provider: provider,
                ),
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
              provider.removeTorrent(widget.torrentId, deleteFiles: false);
              Navigator.of(context).pop();
            },
            child: Text('Remove Only',
                style: GoogleFonts.inter(color: tx.paused)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext);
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
  final int torrentId;
  final TorrentInfo info;
  final TorrentProvider provider;

  const _InfoTab({
    required this.torrentId,
    required this.info,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final rawMagnet = provider.magnetUriFor(torrentId);
    final magnetUri =
        (rawMagnet != null && rawMagnet.isNotEmpty) ? rawMagnet : null;
    final category = provider.categoryFor(torrentId);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.label_outline_rounded, size: 16),
              label: Text(category),
              onPressed: () => _pickCategory(context, category),
            ),
            if (magnetUri != null) ...[
              ActionChip(
                avatar: const Icon(Icons.content_copy_rounded, size: 16),
                label: const Text('Copy Magnet'),
                onPressed: () async {
                  await FileActions.copyText(magnetUri);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Magnet link copied')),
                    );
                  }
                },
              ),
              ActionChip(
                avatar: const Icon(Icons.share_rounded, size: 16),
                label: const Text('Share Magnet'),
                onPressed: () async {
                  await FileActions.shareMagnet(
                    magnetUri,
                    subject: info.displayName,
                  );
                },
              ),
            ],
            if (info.savePath.isNotEmpty)
              ActionChip(
                avatar: const Icon(Icons.folder_open_rounded, size: 16),
                label: const Text('Open Folder'),
                onPressed: () async {
                  final err = await FileActions.openFolder(info.savePath);
                  if (err != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(err)),
                    );
                  }
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        _InfoCard(title: 'Torrent Details', items: [
          _InfoItem('Name', info.displayName),
          _InfoItem('Category', category),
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

  Future<void> _pickCategory(BuildContext context, String current) async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => _DetailCategoryDialog(
        availableCategories: provider.availableCategories,
        currentCategory: current,
      ),
    );
    if (chosen != null && chosen.trim().isNotEmpty) {
      provider.setCategory(torrentId, chosen.trim());
    }
  }
}

class _DetailCategoryDialog extends StatefulWidget {
  final List<String> availableCategories;
  final String currentCategory;

  const _DetailCategoryDialog({
    required this.availableCategories,
    required this.currentCategory,
  });

  @override
  State<_DetailCategoryDialog> createState() => _DetailCategoryDialogState();
}

class _DetailCategoryDialogState extends State<_DetailCategoryDialog> {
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
        'Change Category',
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
  void initState() {
    super.initState();
    _priorities.addAll(widget.provider.filePrioritiesFor(widget.torrentId));
  }

  @override
  void didUpdateWidget(covariant _FilesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.torrentId != widget.torrentId) {
      _priorities
        ..clear()
        ..addAll(widget.provider.filePrioritiesFor(widget.torrentId));
    }
  }

  void _savePriorities(int fileCount) {
    widget.provider.setFilePriorityMap(
      widget.torrentId,
      Map<int, int>.from(_priorities),
      fileCount,
    );
  }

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

    // Seed any newly seen file index from persisted priorities (default normal)
    final saved = widget.provider.filePrioritiesFor(widget.torrentId);
    for (final f in files) {
      _priorities.putIfAbsent(
        f.index,
        () => saved[f.index] ?? FilePriority.normal,
      );
    }

    final selectedCount = files
        .where((f) => (_priorities[f.index] ?? FilePriority.normal) > FilePriority.skip)
        .length;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Row(
            children: [
              Text(
                '$selectedCount / ${files.length} selected',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tx.textSecondary,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: selectedCount == files.length
                    ? null
                    : () {
                        setState(() {
                          for (final f in files) {
                            final cur =
                                _priorities[f.index] ?? FilePriority.normal;
                            if (cur == FilePriority.skip) {
                              _priorities[f.index] = FilePriority.normal;
                            }
                          }
                        });
                        _savePriorities(files.length);
                      },
                child: const Text('Select All'),
              ),
              TextButton(
                onPressed: selectedCount == 0
                    ? null
                    : () {
                        setState(() {
                          for (final f in files) {
                            _priorities[f.index] = FilePriority.skip;
                          }
                        });
                        _savePriorities(files.length);
                      },
                child: const Text('Deselect All'),
              ),
            ],
          ),
        ),
        Divider(color: tx.border, height: 1),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: files.length,
            separatorBuilder: (_, __) => Divider(color: tx.border, height: 1),
            itemBuilder: (context, index) {
              final file = files[index];
              final priority = _priorities[file.index] ?? FilePriority.normal;
              VoidCallback? onOpenFile;
              if (info.savePath.isNotEmpty) {
                final candidate = _joinFilePath(info.savePath, file.name);
                if (info.progress >= 1.0 || _fileExistsSafe(candidate)) {
                  onOpenFile = () async {
                    final err = await FileActions.openFile(candidate);
                    if (err != null && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(err)),
                      );
                    }
                  };
                }
              }

              return _FileListItem(
                file: file,
                priority: priority,
                onToggleEnabled: (value) {
                  setState(() {
                    _priorities[file.index] =
                        value ? FilePriority.normal : FilePriority.skip;
                  });
                  _savePriorities(files.length);
                },
                onPriorityChanged: (nextPriority) {
                  setState(() {
                    _priorities[file.index] = nextPriority;
                  });
                  _savePriorities(files.length);
                },
                onOpenFile: onOpenFile,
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
          ),
        ),
      ],
    );
  }
}

class _FileListItem extends StatelessWidget {
  final FileInfo file;
  final int priority;
  final ValueChanged<bool> onToggleEnabled;
  final ValueChanged<int> onPriorityChanged;
  final VoidCallback? onOpenFile;
  final VoidCallback? onStream;

  const _FileListItem({
    required this.file,
    required this.priority,
    required this.onToggleEnabled,
    required this.onPriorityChanged,
    this.onOpenFile,
    this.onStream,
  });

  Color _priorityColor(TxColors tx, ColorScheme cs) {
    switch (priority) {
      case FilePriority.skip:
        return tx.textMuted;
      case FilePriority.low:
        return tx.checking;
      case FilePriority.high:
        return tx.seeding;
      case FilePriority.normal:
      default:
        return cs.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final enabled = priority > FilePriority.skip;
    final pColor = _priorityColor(tx, cs);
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
            width: 36,
            height: 36,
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
          const SizedBox(width: 4),
          PopupMenuButton<int>(
            tooltip: 'File priority',
            onSelected: onPriorityChanged,
            itemBuilder: (_) => [
              for (final p in FilePriority.all)
                PopupMenuItem<int>(
                  value: p,
                  child: Row(
                    children: [
                      Icon(
                        p == priority
                            ? Icons.check_rounded
                            : Icons.circle_outlined,
                        size: 16,
                        color: p == priority ? cs.primary : tx.textSecondary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        FilePriority.label(p),
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight:
                              p == priority ? FontWeight.w600 : FontWeight.w400,
                          color: tx.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
              decoration: BoxDecoration(
                color: pColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: pColor.withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    FilePriority.label(priority),
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: pColor,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.arrow_drop_down_rounded, size: 15, color: pColor),
                ],
              ),
            ),
          ),
          if (onOpenFile != null)
            IconButton(
              icon: const Icon(Icons.open_in_new_rounded, size: 20),
              color: tx.seeding,
              onPressed: onOpenFile,
              tooltip: 'Open File',
              visualDensity: VisualDensity.compact,
            ),
          if (onStream != null)
            IconButton(
              icon: const Icon(Icons.play_circle_outline_rounded, size: 22),
              color: cs.primary,
              onPressed: onStream,
              tooltip: 'Stream',
              visualDensity: VisualDensity.compact,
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
            _InfoItem(
                'DHT Discovery', settings.enableDht ? 'Enabled' : 'Disabled'),
            _InfoItem(
                'uTP Transport', settings.enableUtp ? 'Enabled' : 'Disabled'),
            _InfoItem('UPnP / NAT-PMP',
                settings.enableUpnp ? 'Enabled' : 'Disabled'),
            _InfoItem('Has Metadata', info.hasMetadata ? 'Yes' : 'Fetching…'),
            _InfoItem(
                'Seeds / Peers Found', '${info.numSeeds} / ${info.numPeers}'),
            if (info.errorMsg.isNotEmpty) _InfoItem('Last Error', info.errorMsg),
          ],
          footerNote:
              'Individual tracker URLs and scrape statuses are not exposed by libtorrent_flutter 2.0.0.',
        ),
      ],
    );
  }
}
