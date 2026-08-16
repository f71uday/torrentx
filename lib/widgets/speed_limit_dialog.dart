import 'package:flutter/material.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      backgroundColor: isDark ? AppColors.surface : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      title: Row(
        children: [
          const Icon(Icons.speed_rounded, color: AppColors.accent, size: 22),
          const SizedBox(width: 10),
          Text(
            'Speed Limits',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.textPrimary : AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Enter 0 for unlimited speed.',
            style: GoogleFonts.inter(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _SpeedField(
            label: 'Download Limit (KB/s)',
            controller: _dlController,
            icon: Icons.arrow_downward_rounded,
            color: AppColors.download,
          ),
          const SizedBox(height: 12),
          _SpeedField(
            label: 'Upload Limit (KB/s)',
            controller: _ulController,
            icon: Icons.arrow_upward_rounded,
            color: AppColors.upload,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel',
              style: GoogleFonts.inter(color: AppColors.textSecondary)),
        ),
        FilledButton(
          onPressed: _apply,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: Colors.black,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Text('Apply',
              style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
        ),
      ],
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
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: GoogleFonts.inter(fontSize: 14),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: color, size: 18),
        suffixText: 'KB/s',
        suffixStyle:
            GoogleFonts.inter(fontSize: 12, color: AppColors.textSecondary),
      ),
    );
  }
}
