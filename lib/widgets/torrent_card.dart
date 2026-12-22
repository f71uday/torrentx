import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../core/constants.dart';
import '../models/torrent_item.dart';
import 'progress_bar.dart';
import 'speed_indicator.dart';

class TorrentCard extends StatelessWidget {
  final int torrentId;
  final TorrentInfo info;
  final bool isSelected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTogglePause;

  const TorrentCard({
    super.key,
    required this.torrentId,
    required this.info,
    this.isSelected = false,
    this.onTap,
    this.onLongPress,
    this.onTogglePause,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final status = info.appStatus;
    final statusColor = info.statusColorFor(tx);
    final isActive =
        status == TorrentStatus.downloading || status == TorrentStatus.seeding;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: isSelected ? statusColor.withValues(alpha: 0.08) : tx.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? statusColor.withValues(alpha: 0.5) : tx.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(14),
        splashColor: statusColor.withValues(alpha: 0.08),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Row 1: Status dot + Name + Size badge + optional quick pause/resume
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 8),
                    child: _StatusDot(color: statusColor, animate: isActive),
                  ),
                  Expanded(
                    child: Text(
                      info.displayName,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: tx.textPrimary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: tx.inputFill,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: tx.border),
                    ),
                    child: Text(
                      info.formattedSize,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: tx.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (onTogglePause != null) ...[
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 18,
                        tooltip: info.isPaused ? 'Resume' : 'Pause',
                        onPressed: onTogglePause,
                        icon: Icon(
                          info.isPaused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          color: info.isPaused ? tx.seeding : tx.paused,
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 10),

              // Progress Bar
              TorrentProgressBar(
                progress: info.progress,
                color: statusColor,
                height: 5,
                animated: false,
              ),

              const SizedBox(height: 8),

              // Row 2: Progress % + ETA/Ratio + Speeds
              Row(
                children: [
                  Text(
                    info.formattedProgress,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: statusColor,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (status == TorrentStatus.downloading)
                    Text(
                      'ETA ${info.etaString}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: tx.textSecondary,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  else if (status == TorrentStatus.seeding ||
                      status == TorrentStatus.finished)
                    Text(
                      'Ratio ${info.ratio}',
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: tx.seeding,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    )
                  else if (status == TorrentStatus.error &&
                      info.errorMsg.isNotEmpty)
                    Expanded(
                      child: Text(
                        info.errorMsg,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: tx.error,
                        ),
                      ),
                    ),
                  if (status != TorrentStatus.error || info.errorMsg.isEmpty)
                    const Spacer(),
                  const SizedBox(width: 8),
                  SpeedIndicator(
                    downloadRate: info.downloadRate,
                    uploadRate: info.uploadRate,
                    compact: true,
                  ),
                ],
              ),

              const SizedBox(height: 6),

              // Row 3: Peers + Seeds + Status Chip
              Row(
                children: [
                  Icon(Icons.people_outline_rounded,
                      size: 13, color: tx.textSecondary),
                  const SizedBox(width: 3),
                  Text(
                    'P: ${info.numPeers}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: tx.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Icon(Icons.cloud_outlined, size: 13, color: tx.textSecondary),
                  const SizedBox(width: 3),
                  Text(
                    'S: ${info.numSeeds}',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: tx.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      info.statusLabel,
                      style: GoogleFonts.inter(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusDot extends StatefulWidget {
  final Color color;
  final bool animate;
  const _StatusDot({required this.color, required this.animate});

  @override
  State<_StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<_StatusDot>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _anim;

  @override
  void initState() {
    super.initState();
    _syncController();
  }

  @override
  void didUpdateWidget(_StatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animate != widget.animate) {
      _syncController();
    }
  }

  void _syncController() {
    if (widget.animate && _controller == null) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1100),
      )..repeat(reverse: true);
      _anim = Tween<double>(begin: 0.45, end: 1.0).animate(
        CurvedAnimation(parent: _controller!, curve: Curves.easeInOut),
      );
    } else if (!widget.animate && _controller != null) {
      _controller!.dispose();
      _controller = null;
      _anim = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.animate || _anim == null) {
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
      animation: _anim!,
      builder: (_, __) => Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: _anim!.value),
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.45 * _anim!.value),
              blurRadius: 4,
              spreadRadius: 0.5,
            ),
          ],
        ),
      ),
    );
  }
}
