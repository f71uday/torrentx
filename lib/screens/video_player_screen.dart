import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import '../providers/torrent_provider.dart';
import '../utils/formatter.dart';

class VideoPlayerScreen extends StatefulWidget {
  final int torrentId;
  final int fileIndex;
  final String title;

  const VideoPlayerScreen({
    super.key,
    required this.torrentId,
    required this.fileIndex,
    required this.title,
  });

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen> {
  Player? _player;
  VideoController? _videoController;
  TorrentProvider? _torrentProvider;
  StreamInfo? _initialStream;
  String? _error;
  bool _starting = true;
  bool _showOverlay = true;

  @override
  void initState() {
    super.initState();
    _unlockOrientations();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initStream());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _torrentProvider ??= context.read<TorrentProvider>();
  }

  void _unlockOrientations() {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
        DeviceOrientation.portraitUp,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  void _restoreOrientations() {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  Future<void> _initStream() async {
    final provider = _torrentProvider;
    if (provider == null) return;

    final stream = provider.startStream(
      widget.torrentId,
      fileIndex: widget.fileIndex,
    );

    if (!mounted) {
      if (stream != null) provider.stopStream(stream.id);
      return;
    }

    if (stream == null) {
      setState(() {
        _starting = false;
        _error = provider.errorMessage.isNotEmpty
            ? provider.errorMessage
            : 'Unable to start stream for this file.';
      });
      return;
    }

    try {
      final player = Player();
      final controller = VideoController(player);
      _initialStream = stream;
      _player = player;
      _videoController = controller;
      await player.open(Media(stream.url));
      if (mounted) {
        setState(() => _starting = false);
      }
    } catch (e) {
      provider.stopStream(stream.id);
      _initialStream = null;
      if (mounted) {
        setState(() {
          _starting = false;
          _error = 'Failed to initialize video player: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    final stream = _initialStream;
    if (stream != null) {
      _torrentProvider?.stopStream(stream.id);
    }
    _player?.dispose();
    _restoreOrientations();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TorrentProvider>();
    final liveStream = _initialStream != null
        ? (provider.streams[_initialStream!.id] ?? _initialStream!)
        : null;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: _starting
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 16),
                      Text(
                        'Preparing stream…',
                        style: GoogleFonts.inter(
                            color: Colors.white70, fontSize: 14),
                      ),
                    ],
                  )
                : _error != null
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded,
                                color: Colors.redAccent, size: 48),
                            const SizedBox(height: 12),
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: () => Navigator.of(context).pop(),
                              child: const Text('Close'),
                            ),
                          ],
                        ),
                      )
                    : _videoController != null
                        ? GestureDetector(
                            onTap: () =>
                                setState(() => _showOverlay = !_showOverlay),
                            child: Video(
                              controller: _videoController!,
                              controls: AdaptiveVideoControls,
                            ),
                          )
                        : const SizedBox.shrink(),
          ),

          // Top bar overlay with title & live stream buffer stats
          if (_showOverlay || _starting || _error != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 8, 16, 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                        tooltip: 'Close player',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (liveStream != null)
                              Text(
                                _streamStatusText(liveStream),
                                style: GoogleFonts.inter(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          _showOverlay
                              ? Icons.visibility_off_outlined
                              : Icons.info_outline_rounded,
                          color: Colors.white70,
                          size: 20,
                        ),
                        tooltip: 'Toggle stream stats',
                        onPressed: () =>
                            setState(() => _showOverlay = !_showOverlay),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _streamStatusText(StreamInfo s) {
    final pct = (s.bufferPct * 100).round();
    final speed = Formatter.formatSpeed(s.downloadRate);
    final state = switch (s.streamState) {
      StreamState.buffering => 'Buffering',
      StreamState.ready => 'Ready',
      StreamState.seeking => 'Seeking',
      StreamState.error => 'Error',
      StreamState.idle => 'Idle',
    };
    return '$state • Buffer $pct% (${s.bufferSeconds.toStringAsFixed(1)}s) • $speed • ${s.activePeers} peers';
  }
}
