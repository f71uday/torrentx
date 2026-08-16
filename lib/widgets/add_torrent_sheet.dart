import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../providers/torrent_provider.dart';
import '../providers/settings_provider.dart';

class AddTorrentSheet extends StatefulWidget {
  const AddTorrentSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddTorrentSheet(),
    );
  }

  @override
  State<AddTorrentSheet> createState() => _AddTorrentSheetState();
}

class _AddTorrentSheetState extends State<AddTorrentSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _magnetController = TextEditingController();
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _magnetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.surface : Colors.white;
    final bottomPad = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      padding: EdgeInsets.only(bottom: bottomPad),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: const Border(
              top: BorderSide(color: AppColors.border, width: 1)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),

              // Title
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded,
                        color: AppColors.accent, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      'Add Torrent',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Tab bar
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.inputFill : AppColors.lightBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TabBar(
                  controller: _tabController,
                  labelStyle: GoogleFonts.inter(
                      fontSize: 13, fontWeight: FontWeight.w600),
                  unselectedLabelStyle:
                      GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w400),
                  indicator: BoxDecoration(
                    color: AppColors.accent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  labelColor: Colors.black,
                  unselectedLabelColor: AppColors.textSecondary,
                  dividerHeight: 0,
                  padding: const EdgeInsets.all(3),
                  tabs: const [
                    Tab(text: 'Magnet Link'),
                    Tab(text: '.torrent File'),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Tab views
              SizedBox(
                height: 200,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _MagnetTab(
                      controller: _magnetController,
                      isLoading: _isLoading,
                      error: _error,
                      onSubmit: _addMagnet,
                    ),
                    _FileTab(
                      isLoading: _isLoading,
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

  Future<void> _addMagnet() async {
    final uri = _magnetController.text.trim();
    if (uri.isEmpty) {
      setState(() => _error = 'Please enter a magnet link');
      return;
    }
    if (!uri.startsWith('magnet:')) {
      setState(() => _error = 'Not a valid magnet link');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    final provider = context.read<TorrentProvider>();
    final id = provider.addMagnet(uri);

    setState(() => _isLoading = false);

    if (id != null) {
      if (mounted) Navigator.of(context).pop();
    } else {
      setState(() => _error = 'Failed to add magnet link');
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

      if (result != null && result.files.single.path != null) {
        final path = result.files.single.path!;
        final provider = context.read<TorrentProvider>();
        final id = provider.addTorrentFile(path);

        if (id != null) {
          if (mounted) Navigator.of(context).pop();
        } else {
          setState(() => _error = 'Failed to add torrent file');
        }
      }
    } catch (e) {
      setState(() => _error = 'Error picking file: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

class _MagnetTab extends StatelessWidget {
  final TextEditingController controller;
  final bool isLoading;
  final String? error;
  final VoidCallback onSubmit;

  const _MagnetTab({
    required this.controller,
    required this.isLoading,
    this.error,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: controller,
            autofocus: false,
            maxLines: 3,
            style: GoogleFonts.robotoMono(fontSize: 12),
            decoration: const InputDecoration(
              hintText: 'magnet:?xt=urn:btih:...',
              prefixIcon: Icon(Icons.link_rounded, color: AppColors.accent),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              error!,
              style: GoogleFonts.inter(
                  fontSize: 12, color: AppColors.error),
            ),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: isLoading ? null : onSubmit,
            icon: isLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.black))
                : const Icon(Icons.add_rounded),
            label: Text('Add Magnet',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTab extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onPick;

  const _FileTab({required this.isLoading, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.accent.withOpacity(0.4),
                style: BorderStyle.solid,
              ),
            ),
            child: Column(
              children: [
                Icon(Icons.folder_open_rounded,
                    size: 40, color: AppColors.accent),
                const SizedBox(height: 8),
                Text(
                  'Select a .torrent file from storage',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: isLoading ? null : onPick,
                  icon: isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.black))
                      : const Icon(Icons.upload_file_rounded),
                  label: Text('Browse Files',
                      style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
