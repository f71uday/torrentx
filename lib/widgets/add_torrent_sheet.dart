import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../providers/torrent_provider.dart';

class AddTorrentSheet extends StatefulWidget {
  final String? initialMagnet;
  const AddTorrentSheet({super.key, this.initialMagnet});

  static Future<void> show(BuildContext context, {String? initialMagnet}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTorrentSheet(initialMagnet: initialMagnet),
    );
  }

  @override
  State<AddTorrentSheet> createState() => _AddTorrentSheetState();
}

class _AddTorrentSheetState extends State<AddTorrentSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late TextEditingController _magnetController;
  bool _isLoading = false;
  String? _error;
  String? _customSavePath;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _magnetController = TextEditingController(text: widget.initialMagnet ?? '');
  }

  @override
  void dispose() {
    _tabController.dispose();
    _magnetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: bottomPad),
      child: Container(
        decoration: BoxDecoration(
          color: tx.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: tx.border, width: 1)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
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
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded,
                        color: cs.primary, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'Add Torrent',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: tx.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _pickSavePath,
                      icon: const Icon(Icons.folder_outlined, size: 16),
                      label: Text(
                        _customSavePath == null ? 'Default folder' : 'Custom',
                        style: GoogleFonts.inter(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              if (_customSavePath != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Save to: $_customSavePath',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            color: tx.textSecondary,
                          ),
                        ),
                      ),
                      IconButton(
                        iconSize: 16,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => setState(() => _customSavePath = null),
                        icon: Icon(Icons.close, color: tx.textSecondary),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: tx.inputFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TabBar(
                  controller: _tabController,
                  labelStyle: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w600),
                  unselectedLabelStyle: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w400),
                  indicator: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: cs.onPrimary,
                  unselectedLabelColor: tx.textSecondary,
                  dividerHeight: 0,
                  padding: const EdgeInsets.all(3),
                  tabs: const [
                    Tab(text: 'Magnet Link'),
                    Tab(text: '.torrent File'),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 220,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _MagnetTab(
                      controller: _magnetController,
                      isLoading: _isLoading,
                      error: _error,
                      onPaste: _pasteFromClipboard,
                      onSubmit: _addMagnet,
                    ),
                    _FileTab(
                      isLoading: _isLoading,
                      error: _error,
                      onPick: _pickFile,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickSavePath() async {
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Choose download folder',
      );
      if (path != null && mounted) {
        setState(() => _customSavePath = path);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Folder picker unavailable: $e');
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      _magnetController.text = text;
      setState(() => _error = null);
    }
  }

  Future<void> _addMagnet() async {
    final uri = _magnetController.text.trim();
    if (uri.isEmpty) {
      setState(() => _error = 'Please enter a magnet link');
      return;
    }
    if (!uri.startsWith('magnet:')) {
      setState(() => _error = 'Not a valid magnet link (must start with magnet:)');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final provider = context.read<TorrentProvider>();
    final id = provider.addMagnet(uri, savePath: _customSavePath);

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (id != null) {
      Navigator.of(context).pop();
    } else {
      setState(
        () => _error = provider.errorMessage.isNotEmpty
            ? provider.errorMessage
            : 'Failed to add magnet link',
      );
    }
  }

  Future<void> _pickFile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['torrent'],
      );

      if (!mounted) return;
      if (result != null && result.files.single.path != null) {
        final path = result.files.single.path!;
        final provider = context.read<TorrentProvider>();
        final id = await provider.addTorrentFile(path, savePath: _customSavePath);

        if (!mounted) return;
        if (id != null) {
          Navigator.of(context).pop();
        } else {
          setState(
            () => _error = provider.errorMessage.isNotEmpty
                ? provider.errorMessage
                : 'Failed to add torrent file',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Error picking file: $e');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

class _MagnetTab extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final String? error;
  final VoidCallback onPaste;
  final VoidCallback onSubmit;

  const _MagnetTab({
    required this.controller,
    required this.isLoading,
    this.error,
    required this.onPaste,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            maxLines: 3,
            style: GoogleFonts.robotoMono(fontSize: 12, color: tx.textPrimary),
            decoration: InputDecoration(
              hintText: 'magnet:?xt=urn:btih:...',
              prefixIcon: Icon(Icons.link_rounded, color: cs.primary),
              suffixIcon: IconButton(
                tooltip: 'Paste',
                icon: Icon(Icons.content_paste_rounded,
                    size: 18, color: tx.textSecondary),
                onPressed: onPaste,
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(fontSize: 12, color: tx.error),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: isLoading ? null : onSubmit,
            icon: isLoading
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: cs.onPrimary),
                  )
                : const Icon(Icons.add_rounded),
            label: Text('Add Magnet',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTab extends StatelessWidget {
  final bool isLoading;
  final String? error;
  final VoidCallback onPick;

  const _FileTab({
    required this.isLoading,
    this.error,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: tx.inputFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
            ),
            child: Column(
              children: [
                Icon(Icons.folder_open_rounded, size: 40, color: cs.primary),
                const SizedBox(height: 8),
                Text(
                  'Select a .torrent file from storage',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: tx.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(fontSize: 12, color: tx.error),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: isLoading ? null : onPick,
                  icon: isLoading
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: cs.onPrimary),
                        )
                      : const Icon(Icons.upload_file_rounded),
                  label: Text('Browse Files',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
