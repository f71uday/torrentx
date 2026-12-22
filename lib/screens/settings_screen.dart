import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../core/storage_paths.dart';
import '../providers/settings_provider.dart';
import '../providers/torrent_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer2<SettingsProvider, TorrentProvider>(
      builder: (context, settingsProvider, torrentProvider, _) {
        final s = settingsProvider.settings;
        final tx = context.tx;
        final cs = Theme.of(context).colorScheme;
        final effectivePath = s.savePath.isNotEmpty
            ? s.savePath
            : (torrentProvider.resolvedSavePath.isNotEmpty
                ? torrentProvider.resolvedSavePath
                : 'Platform default');

        return Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(
              AppStrings.settings,
              style:
                  GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 20),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Appearance ─────────────────────────────────────────────
              const _SectionHeader('Appearance'),
              _SettingsCard(children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme Mode',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: tx.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.system,
                              icon: Icon(Icons.brightness_auto_rounded, size: 16),
                              label: Text('System'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.light,
                              icon: Icon(Icons.light_mode_rounded, size: 16),
                              label: Text('Light'),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              icon: Icon(Icons.dark_mode_rounded, size: 16),
                              label: Text('Dark'),
                            ),
                          ],
                          selected: {s.themeMode},
                          onSelectionChanged: (sel) =>
                              settingsProvider.setThemeMode(sel.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ]),

              // ── Storage ────────────────────────────────────────────────
              const _SectionHeader('Storage'),
              _SettingsCard(children: [
                ListTile(
                  leading: _IconBox(icon: Icons.folder_rounded, color: cs.primary),
                  title: Text('Download Folder',
                      style: GoogleFonts.inter(
                          fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: Text(
                    effectivePath,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                        fontSize: 12, color: tx.textSecondary),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (s.savePath.isNotEmpty)
                        IconButton(
                          tooltip: 'Reset to default',
                          icon: const Icon(Icons.restore_rounded, size: 18),
                          onPressed: () =>
                              settingsProvider.update(s.copyWith(savePath: '')),
                        ),
                      IconButton(
                        tooltip: 'Choose folder',
                        icon: const Icon(Icons.folder_open_rounded, size: 18),
                        onPressed: () async {
                          final picked =
                              await FilePicker.platform.getDirectoryPath(
                            dialogTitle: 'Select default download folder',
                          );
                          if (picked == null) return;
                          final writable =
                              await StoragePaths.ensureWritableFolder(picked);
                          if (!context.mounted) return;
                          if (!writable) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Android restricts direct writes to that folder. Use the default app folder or an app-accessible folder.',
                                ),
                              ),
                            );
                            return;
                          }
                          await settingsProvider
                              .update(s.copyWith(savePath: picked));
                        },
                      ),
                    ],
                  ),
                ),
              ]),

              // ── Download ───────────────────────────────────────────────
              const _SectionHeader('Download'),
              _SettingsCard(children: [
                _TextFieldTile(
                  icon: Icons.arrow_downward_rounded,
                  title: 'Download Limit',
                  subtitle: '0 = unlimited',
                  suffix: 'KB/s',
                  value: s.downloadLimitKBs.toString(),
                  allowDecimal: false,
                  color: tx.download,
                  onSaved: (val) {
                    final v = int.tryParse(val.trim()) ?? 0;
                    settingsProvider.update(
                        s.copyWith(downloadLimitKBs: v.clamp(0, 1000000)));
                  },
                ),
                Divider(color: tx.border, height: 1),
                _TextFieldTile(
                  icon: Icons.arrow_upward_rounded,
                  title: 'Upload Limit',
                  subtitle: '0 = unlimited',
                  suffix: 'KB/s',
                  value: s.uploadLimitKBs.toString(),
                  allowDecimal: false,
                  color: tx.upload,
                  onSaved: (val) {
                    final v = int.tryParse(val.trim()) ?? 0;
                    settingsProvider.update(
                        s.copyWith(uploadLimitKBs: v.clamp(0, 1000000)));
                  },
                ),
                Divider(color: tx.border, height: 1),
                _TextFieldTile(
                  icon: Icons.link_rounded,
                  title: 'Connections Limit',
                  subtitle: 'Concurrent requests (5–500)',
                  suffix: '',
                  value: s.connectionsLimit.toString(),
                  allowDecimal: false,
                  color: cs.primary,
                  onSaved: (val) {
                    final v = int.tryParse(val.trim()) ?? 50;
                    settingsProvider
                        .update(s.copyWith(connectionsLimit: v.clamp(5, 500)));
                  },
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.wifi_rounded,
                  title: 'Wi-Fi Only',
                  subtitle: 'Pause transfers when off Wi-Fi/Ethernet',
                  value: s.wifiOnly,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(wifiOnly: v)),
                ),
              ]),

              // ── Protocol & Privacy ─────────────────────────────────────
              const _SectionHeader('Protocol & Privacy'),
              _SettingsCard(children: [
                _SwitchTile(
                  icon: Icons.lock_outline_rounded,
                  title: 'Force Encryption',
                  subtitle: 'Require encrypted peer connections (MSE/PE)',
                  value: s.forceEncrypt,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(forceEncrypt: v)),
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.hub_outlined,
                  title: 'Enable DHT',
                  subtitle: 'Trackerless peer discovery',
                  value: s.enableDht,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(enableDht: v)),
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.swap_calls_rounded,
                  title: 'Enable uTP',
                  subtitle: 'UDP-based NAT traversal transport',
                  value: s.enableUtp,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(enableUtp: v)),
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.router_outlined,
                  title: 'Enable UPnP / NAT-PMP',
                  subtitle: 'Automatic router port forwarding',
                  value: s.enableUpnp,
                  onChanged: (v) =>
                      settingsProvider.update(s.copyWith(enableUpnp: v)),
                ),
              ]),

              // ── Seeding ────────────────────────────────────────────────
              const _SectionHeader('Seeding'),
              _SettingsCard(children: [
                _TextFieldTile(
                  icon: Icons.balance_rounded,
                  title: 'Seed Ratio Limit',
                  subtitle: '0 = no limit',
                  suffix: 'x',
                  value: s.seedRatioLimit.toStringAsFixed(2),
                  allowDecimal: true,
                  color: tx.seeding,
                  onSaved: (val) {
                    final v = double.tryParse(val.trim()) ?? 0;
                    settingsProvider
                        .update(s.copyWith(seedRatioLimit: v.clamp(0, 100)));
                  },
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.stop_circle_outlined,
                  title: 'Stop on Ratio Reached',
                  subtitle: 'Pause seeding when ratio limit is met',
                  value: s.stopSeedOnRatioReached,
                  onChanged: (v) => settingsProvider
                      .update(s.copyWith(stopSeedOnRatioReached: v)),
                ),
              ]),

              // ── RSS ────────────────────────────────────────────────────
              const _SectionHeader('RSS'),
              _SettingsCard(children: [
                ListTile(
                  leading: _IconBox(icon: Icons.rss_feed_rounded, color: cs.primary),
                  title: Text(
                    'Auto-Refresh Interval',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: tx.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    switch (s.rssRefreshIntervalMinutes) {
                      0 => 'Manual only',
                      15 => 'Every 15 minutes',
                      30 => 'Every 30 minutes',
                      60 => 'Every 1 hour',
                      180 => 'Every 3 hours',
                      final m => 'Every $m minutes',
                    },
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: tx.textSecondary,
                    ),
                  ),
                  trailing: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: const [0, 15, 30, 60, 180]
                              .contains(s.rssRefreshIntervalMinutes)
                          ? s.rssRefreshIntervalMinutes
                          : 30,
                      items: const [
                        DropdownMenuItem(value: 0, child: Text('Manual')),
                        DropdownMenuItem(value: 15, child: Text('15m')),
                        DropdownMenuItem(value: 30, child: Text('30m')),
                        DropdownMenuItem(value: 60, child: Text('1h')),
                        DropdownMenuItem(value: 180, child: Text('3h')),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          settingsProvider.update(
                            s.copyWith(rssRefreshIntervalMinutes: val),
                          );
                        }
                      },
                    ),
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                ),
                Divider(color: tx.border, height: 1),
                _SwitchTile(
                  icon: Icons.notifications_active_outlined,
                  title: 'Auto-Download Notifications',
                  subtitle: 'Notify when an RSS rule adds a torrent',
                  value: s.rssNotifyAutoDownload,
                  onChanged: (v) => settingsProvider
                      .update(s.copyWith(rssNotifyAutoDownload: v)),
                ),
              ]),

              // ── Notifications & Safety ─────────────────────────────────
              const _SectionHeader('Notifications & Safety'),
              _SettingsCard(children: [
                _SwitchTile(
                  icon: Icons.notifications_outlined,
                  title: 'Download Complete',
                  subtitle: 'Notify when a download finishes',
                  value: s.showNotifications,
                  onChanged: (v) => settingsProvider
                      .update(s.copyWith(showNotifications: v)),
                ),
                Divider(color: tx.border, height: 1),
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
              const _SectionHeader('About'),
              _SettingsCard(children: [
                const _AboutTile(
                  icon: Icons.info_outline_rounded,
                  title: AppStrings.appName,
                  subtitle:
                      'Version ${AppStrings.appVersion} • MIT License',
                ),
                Divider(color: tx.border, height: 1),
                _AboutTile(
                  icon: Icons.code_rounded,
                  title: 'Torrent Engine',
                  subtitle:
                      'libtorrent ${torrentProvider.libraryVersion} via libtorrent_flutter (GPL-3.0)',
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

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Text(
        title.toUpperCase(),
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: cs.primary,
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
    final tx = context.tx;
    return Container(
      decoration: BoxDecoration(
        color: tx.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tx.border),
      ),
      child: Column(children: children),
    );
  }
}

class _IconBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  const _IconBox({required this.icon, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, color: color, size: 20),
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
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _IconBox(icon: icon, color: cs.primary),
      title: Text(title,
          style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: tx.textPrimary)),
      subtitle: Text(subtitle,
          style: GoogleFonts.inter(fontSize: 12, color: tx.textSecondary)),
      trailing: Switch(value: value, onChanged: onChanged),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }
}

class _TextFieldTile extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String suffix;
  final String value;
  final bool allowDecimal;
  final Color color;
  final ValueChanged<String> onSaved;

  const _TextFieldTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.suffix,
    required this.value,
    required this.allowDecimal,
    required this.color,
    required this.onSaved,
  });

  @override
  State<_TextFieldTile> createState() => _TextFieldTileState();
}

class _TextFieldTileState extends State<_TextFieldTile> {
  late TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) {
      widget.onSaved(_controller.text);
    }
  }

  @override
  void didUpdateWidget(_TextFieldTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && _controller.text != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.tx;
    return ListTile(
      leading: _IconBox(icon: widget.icon, color: widget.color),
      title: Text(titleText,
          style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: tx.textPrimary)),
      subtitle: Text(widget.subtitle,
          style: GoogleFonts.inter(fontSize: 12, color: tx.textSecondary)),
      trailing: SizedBox(
        width: 110,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          keyboardType: TextInputType.numberWithOptions(
            decimal: widget.allowDecimal,
          ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              widget.allowDecimal ? RegExp(r'[0-9.]') : RegExp(r'[0-9]'),
            ),
          ],
          style: GoogleFonts.inter(
            fontSize: 14,
            color: tx.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
          textAlign: TextAlign.right,
          decoration: InputDecoration(
            isDense: true,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            suffixText: widget.suffix.isNotEmpty ? ' ${widget.suffix}' : null,
            suffixStyle:
                GoogleFonts.inter(fontSize: 12, color: tx.textSecondary),
          ),
          onSubmitted: widget.onSaved,
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }

  String get titleText => widget.title;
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
    final tx = context.tx;
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: _IconBox(icon: icon, color: cs.primary),
      title: Text(title,
          style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: tx.textPrimary)),
      subtitle: Text(subtitle,
          style: GoogleFonts.inter(fontSize: 12, color: tx.textSecondary)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
    );
  }
}
