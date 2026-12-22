import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../core/storage_paths.dart';
import '../models/torrent_item.dart';
import '../providers/torrent_provider.dart';
import '../screens/torrent_detail_screen.dart';
import '../utils/magnet_utils.dart';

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
  String _category = 'Uncategorized';
  String? _detectedClipboardMagnet;
  final List<String> _sessionCategories = [];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _magnetController = TextEditingController(text: widget.initialMagnet ?? '');
    if ((widget.initialMagnet ?? '').trim().isEmpty) {
      _detectClipboardMagnet();
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _magnetController.dispose();
    super.dispose();
  }

  Future<void> _detectClipboardMagnet() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (!mounted || !MagnetUtils.isMagnet(text)) return;
      if (_magnetController.text.trim().isNotEmpty &&
          _magnetController.text.trim() == text) {
        return;
      }
      setState(() => _detectedClipboardMagnet = text);
    } catch (_) {
      // Clipboard access can fail on some platforms/headless tests; ignore.
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;
    final providerCategories =
        context.watch<TorrentProvider>().availableCategories;
    final categories = <String>[
      ...providerCategories,
      for (final c in _sessionCategories)
        if (!providerCategories.contains(c)) c,
    ];
    if (!categories.contains(_category)) {
      categories.add(_category);
    }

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
          child: SingleChildScrollView(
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
                          onPressed: () =>
                              setState(() => _customSavePath = null),
                          icon: Icon(Icons.close, color: tx.textSecondary),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                // Category selector row (shared across Magnet & File tabs)
                SizedBox(
                  height: 40,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      if (index == categories.length) {
                        return ActionChip(
                          avatar: Icon(Icons.add_rounded,
                              size: 16, color: cs.primary),
                          label: Text(
                            'Custom',
                            style: GoogleFonts.inter(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                          onPressed: _promptCustomCategory,
                        );
                      }
                      final cat = categories[index];
                      return ChoiceChip(
                        label: Text(
                          cat,
                          style: GoogleFonts.inter(fontSize: 12),
                        ),
                        selected: _category == cat,
                        showCheckmark: false,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _category = cat),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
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
                const SizedBox(height: 14),
                SizedBox(
                  height: _detectedClipboardMagnet != null ? 248 : 210,
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _MagnetTab(
                        controller: _magnetController,
                        detectedMagnet: _detectedClipboardMagnet,
                        isLoading: _isLoading,
                        error: _error,
                        onApplyDetected: () {
                          final detected = _detectedClipboardMagnet;
                          if (detected == null) return;
                          _magnetController.text = detected;
                          setState(() {
                            _detectedClipboardMagnet = null;
                            _error = null;
                          });
                        },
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
      ),
    );
  }

  Future<void> _promptCustomCategory() async {
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => const _CustomCategoryDialog(),
    );
    if (chosen == null || !mounted) return;
    final trimmed = chosen.trim();
    if (trimmed.isEmpty) return;
    setState(() {
      if (!_sessionCategories.contains(trimmed)) {
        _sessionCategories.add(trimmed);
      }
      _category = trimmed;
    });
  }

  Future<void> _pickSavePath() async {
    try {
      final path = await FilePicker.platform.getDirectoryPath(
        dialogTitle: 'Choose download folder',
      );
      if (path == null) return;
      final writable = await StoragePaths.ensureWritableFolder(path);
      if (!mounted) return;
      if (!writable) {
        setState(
          () => _error =
              'Android restricts direct writes to "$path". Use the default app folder instead.',
        );
        return;
      }
      setState(() {
        _customSavePath = path;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Folder picker unavailable: $e');
      }
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isNotEmpty) {
      _magnetController.text = text;
      setState(() {
        _error = null;
        if (text == _detectedClipboardMagnet) {
          _detectedClipboardMagnet = null;
        }
      });
    }
  }

  Future<void> _addMagnet() async {
    final uri = _magnetController.text.trim();
    if (uri.isEmpty) {
      setState(() => _error = 'Please enter a magnet link');
      return;
    }
    if (!MagnetUtils.isMagnet(uri)) {
      setState(
        () => _error = 'Not a valid magnet link (must start with magnet:)',
      );
      return;
    }

    final provider = context.read<TorrentProvider>();
    final existingId = provider.findIdByMagnetOrHash(uri);
    if (existingId != null) {
      final existingName =
          provider.torrents[existingId]?.displayName ?? 'existing torrent';
      final action = await showDialog<_DuplicateAction>(
        context: context,
        builder: (dialogContext) {
          final tx = dialogContext.tx;
          return AlertDialog(
            title: Text(
              'Torrent Already Exists',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                color: tx.textPrimary,
              ),
            ),
            content: Text(
              '"$existingName" is already in your list. Do you want to add it anyway or view the existing torrent?',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: tx.textSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, _DuplicateAction.cancel),
                child: Text('Cancel',
                    style: GoogleFonts.inter(color: tx.textSecondary)),
              ),
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, _DuplicateAction.viewExisting),
                child: const Text('View Existing'),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, _DuplicateAction.addAnyway),
                child: const Text('Add Anyway'),
              ),
            ],
          );
        },
      );

      if (!mounted || action == null || action == _DuplicateAction.cancel) {
        return;
      }
      if (action == _DuplicateAction.viewExisting) {
        final navigator = Navigator.of(context);
        navigator.pop();
        navigator.push(
          MaterialPageRoute(
            builder: (_) => TorrentDetailScreen(torrentId: existingId),
          ),
        );
        return;
      }
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final id = provider.addMagnet(
      uri,
      savePath: _customSavePath,
      category: _category,
    );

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
        final id = await provider.addTorrentFile(
          path,
          savePath: _customSavePath,
          category: _category,
        );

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

enum _DuplicateAction { cancel, viewExisting, addAnyway }

class _CustomCategoryDialog extends StatefulWidget {
  const _CustomCategoryDialog();

  @override
  State<_CustomCategoryDialog> createState() => _CustomCategoryDialogState();
}

class _CustomCategoryDialogState extends State<_CustomCategoryDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return AlertDialog(
      title: Text(
        'Custom Category',
        style: GoogleFonts.inter(
          fontWeight: FontWeight.w700,
          color: tx.textPrimary,
        ),
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(hintText: 'e.g. Documentaries'),
        onSubmitted: (val) => Navigator.pop(context, val.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.inter(color: tx.textSecondary)),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text.trim()),
          child: const Text('Use'),
        ),
      ],
    );
  }
}

class _MagnetTab extends StatelessWidget {
  final TextEditingController controller;
  final String? detectedMagnet;
  final bool isLoading;
  final String? error;
  final VoidCallback onApplyDetected;
  final VoidCallback onPaste;
  final VoidCallback onSubmit;

  const _MagnetTab({
    required this.controller,
    this.detectedMagnet,
    required this.isLoading,
    this.error,
    required this.onApplyDetected,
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
          if (detectedMagnet != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: ActionChip(
                avatar: Icon(Icons.content_paste_go_rounded,
                    size: 16, color: cs.primary),
                label: Text(
                  'Paste detected magnet',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.primary,
                  ),
                ),
                backgroundColor: cs.primary.withValues(alpha: 0.12),
                side: BorderSide(color: cs.primary.withValues(alpha: 0.4)),
                visualDensity: VisualDensity.compact,
                onPressed: onApplyDetected,
              ),
            ),
            const SizedBox(height: 8),
          ],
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
