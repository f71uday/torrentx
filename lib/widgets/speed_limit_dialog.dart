import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../providers/settings_provider.dart';

class SpeedLimitDialog extends StatefulWidget {
  const SpeedLimitDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog(
      context: context,
      builder: (_) => const SpeedLimitDialog(),
    );
  }

  @override
  State<SpeedLimitDialog> createState() => _SpeedLimitDialogState();
}

class _SpeedLimitDialogState extends State<SpeedLimitDialog> {
  late TextEditingController _dlController;
  late TextEditingController _ulController;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>().settings;
    _dlController =
        TextEditingController(text: settings.downloadLimitKBs.toString());
    _ulController =
        TextEditingController(text: settings.uploadLimitKBs.toString());
  }

  @override
  void dispose() {
    _dlController.dispose();
    _ulController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.speed_rounded, color: cs.primary, size: 22),
          const SizedBox(width: 10),
          Text(
            'Speed Limits',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w700,
              color: tx.textPrimary,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter 0 for unlimited speed.',
            style: GoogleFonts.inter(fontSize: 13, color: tx.textSecondary),
          ),
          const SizedBox(height: 16),
          _SpeedField(
            label: 'Download Limit',
            controller: _dlController,
            icon: Icons.arrow_downward_rounded,
            color: tx.download,
          ),
          const SizedBox(height: 12),
          _SpeedField(
            label: 'Upload Limit',
            controller: _ulController,
            icon: Icons.arrow_upward_rounded,
            color: tx.upload,
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              _presetChip('Unlimited', 0, 0),
              _presetChip('1 MB/s', 1024, 512),
              _presetChip('5 MB/s', 5120, 1024),
              _presetChip('10 MB/s', 10240, 2048),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.inter(color: tx.textSecondary)),
        ),
        FilledButton(
          onPressed: _apply,
          child: Text('Apply',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  Widget _presetChip(String label, int dl, int ul) {
    return ActionChip(
      label: Text(label),
      onPressed: () {
        _dlController.text = '$dl';
        _ulController.text = '$ul';
      },
    );
  }

  void _apply() {
    final dl = int.tryParse(_dlController.text.trim()) ?? 0;
    final ul = int.tryParse(_ulController.text.trim()) ?? 0;

    final settingsProvider = context.read<SettingsProvider>();
    settingsProvider.update(
      settingsProvider.settings.copyWith(
        downloadLimitKBs: dl.clamp(0, 1000000),
        uploadLimitKBs: ul.clamp(0, 1000000),
      ),
    );

    Navigator.pop(context);
  }
}

class _SpeedField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final Color color;

  const _SpeedField({
    required this.label,
    required this.controller,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      style: GoogleFonts.inter(fontSize: 14, color: tx.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: color, size: 18),
        suffixText: 'KB/s',
        suffixStyle: GoogleFonts.inter(fontSize: 12, color: tx.textSecondary),
      ),
    );
  }
}
