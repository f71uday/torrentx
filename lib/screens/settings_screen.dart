import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Consumer<SettingsProvider>(
      builder: (context, settingsProvider, _) {
        final s = settingsProvider.settings;

        return Scaffold(
          backgroundColor:
              isDark ? AppColors.background : AppColors.lightBackground,
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(
              'Settings',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 20,
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Appearance ─────────────────────────────────────────────
              _SectionHeader('Appearance'),
              _SettingsCard(children: [
                _SwitchTile(
                  icon: Icons.dark_mode_rounded,
                  title: 'Dark Theme',
                  subtitle: 'Toggle dark/light mode',
                  value: s.themeMode == ThemeMode.dark,
                  onChanged: (_) => settingsProvider.toggleTheme(),
                ),
              ]),

              // ── Download ───────────────────────────────────────────────
              _SectionHeader('Download'),
              _SettingsCard(children: [
                _TextFieldTile(
                  icon: Icons.arrow_downward_rounded,
                  title: 'Download Limit',
                  subtitle: '0 = unlimited',
                  suffix: 'KB/s',
                  value: s.downloadLimitKBs.toString(),
                  color: AppColors.download,
                  onSaved: (val) {
                    final v = int.tryParse(val) ?? 0;
                    settingsProvider.update(
                        s.copyWith(downloadLimitKBs: v.clamp(0, 1000000)));
                  },
                ),
                const Divider(color: AppColors.border, height: 1),
                _TextFieldTile(
                  icon: Icons.arrow_upward_rounded,
                  title: 'Upload Limit',
                  subtitle: '0 = unlimited',
                  suffix: 'KB/s',
                  value: s.uploadLimitKBs.toString(),
                  color: AppColors.upload,
                  onSaved: (val) {
                    final v = int.tryParse(val) ?? 0;
                    settingsProvider.update(
                        s.copyWith(uploadLimitKBs: v.clamp(0, 1000000)));
                  },
                ),
                const Divider(color: AppColors.border, height: 1),
                _TextFieldTile(
                  icon: Icons.link_rounded,
                  title: 'Max Connections',
                  subtitle: 'Maximum peer connections',
                  suffix: '',
                  value: s.maxConnections.toString(),
                  color: AppColors.accent,
                  onSaved: (val) {
                    final v = int.tryParse(val) ?? 200;
                    settingsProvider
                        .update(s.copyWith(maxConnections: v.clamp(10, 5000)));
                  },
                ),
                const Divider(color: AppColors.border, height: 1),
                _SwitchTile(
                  icon: Icons.wifi_rounded,
                  title: 'Wi-Fi Only',
                  subtitle: 'Download only on Wi-Fi',
                  value: s.wifiOnly,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(wifiOnly: v)),
                ),
              ]),

              // ── Seeding ────────────────────────────────────────────────
              _SectionHeader('Seeding'),
              _SettingsCard(children: [
                _TextFieldTile(
                  icon: Icons.balance_rounded,
                  title: 'Seed Ratio Limit',
                  subtitle: '0 = no limit',
                  suffix: 'ratio',
                  value: s.seedRatioLimit.toStringAsFixed(2),
                  color: AppColors.seeding,
                  onSaved: (val) {
                    final v = double.tryParse(val) ?? 0;
                    settingsProvider
                        .update(s.copyWith(seedRatioLimit: v.clamp(0, 100)));
                  },
                ),
                const Divider(color: AppColors.border, height: 1),
                _SwitchTile(
                  icon: Icons.stop_circle_outlined,
                  title: 'Stop on Ratio Reached',
                  subtitle: 'Pause seeding when ratio limit is met',
                  value: s.stopSeedOnRatioReached,
                  onChanged: (v) => settingsProvider
                      .update(s.copyWith(stopSeedOnRatioReached: v)),
                ),
              ]),

              // ── Notifications ──────────────────────────────────────────
              _SectionHeader('Notifications'),
              _SettingsCard(children: [
                _SwitchTile(
                  icon: Icons.notifications_outlined,
                  title: 'Download Complete',
                  subtitle: 'Notify when a download finishes',
                  value: s.showNotifications,
                  onChanged: (v) => settingsProvider
                      .update(s.copyWith(showNotifications: v)),
                ),
              ]),

              // ── Privacy ────────────────────────────────────────────────
              _SectionHeader('Safety'),
              _SettingsCard(children: [
                _SwitchTile(
                  icon: Icons.warning_amber_rounded,
                  title: 'Confirm on Delete',
                  subtitle: 'Ask before removing torrents',
                  value: s.confirmOnDelete,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(confirmOnDelete: v)),
                ),
              ]),

              // ── About ──────────────────────────────────────────────────
              _SectionHeader('About'),
              _SettingsCard(children: [
                _AboutTile(
                  icon: Icons.info_outline_rounded,
                  title: 'TorrentX',
                  subtitle: 'Version 1.0.0 • Powered by libtorrent 2.1.1',
                ),
                const Divider(color: AppColors.border, height: 1),
                _AboutTile(
                  icon: Icons.code_rounded,
                  title: 'Engine',
                  subtitle: 'libtorrent 2.1.1 • DHT • PEX • uTP • Streaming',
                ),
              ]),

              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }
}

// ── Helper Widgets ────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.accent,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;
  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.accent.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.accent, size: 20),
      ),
      title: Text(title,
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle,
          style: GoogleFonts.inter(
              fontSize: 12, color: AppColors.textSecondary)),
      trailing: Switch(value: value, onChanged: onChanged),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }
}

class _TextFieldTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String suffix;
  final String value;
  final Color color;
  final ValueChanged<String> onSaved;

  const _TextFieldTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.suffix,
    required this.value,
    required this.color,
    required this.onSaved,
  });

  @override
  State<_TextFieldTile> createState() => _TextFieldTileState();
}

class _TextFieldTileState extends State<_TextFieldTile> {
  late TextEditingController _controller;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
  }

  @override
  void didUpdateWidget(_TextFieldTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_editing) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: widget.color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(widget.icon, color: widget.color, size: 20),
      ),
      title: Text(widget.title,
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: Text(widget.subtitle,
          style: GoogleFonts.inter(
              fontSize: 12, color: AppColors.textSecondary)),
      trailing: SizedBox(
        width: 100,
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                keyboardType: TextInputType.number,
                style: GoogleFonts.inter(
                    fontSize: 14, color: AppColors.textPrimary),
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  filled: false,
                  suffixText:
                      widget.suffix.isNotEmpty ? widget.suffix : null,
                  suffixStyle: GoogleFonts.inter(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                onTap: () => setState(() => _editing = true),
                onSubmitted: (v) {
                  setState(() => _editing = false);
                  widget.onSaved(v);
                },
              ),
            ),
          ],
        ),
      ),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }
}

class _AboutTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _AboutTile({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: AppColors.accent.withOpacity(0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.accent, size: 20),
      ),
      title: Text(title,
          style: GoogleFonts.inter(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitle,
          style: GoogleFonts.inter(
              fontSize: 12, color: AppColors.textSecondary)),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }
}
