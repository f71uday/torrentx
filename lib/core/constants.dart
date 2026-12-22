import 'package:flutter/material.dart';

// ─── Color Palette ────────────────────────────────────────────────────────────
class AppColors {
  // Dark backgrounds
  static const Color background = Color(0xFF0D1117);
  static const Color surface = Color(0xFF161B22);
  static const Color surfaceVariant = Color(0xFF1C2128);
  static const Color border = Color(0xFF30363D);
  static const Color inputFill = Color(0xFF21262D);

  // Accents
  static const Color accent = Color(0xFF00C8FF);
  static const Color accentDark = Color(0xFF0088B8);

  // Status Colors
  static const Color downloading = Color(0xFF00C8FF);
  static const Color downloadingLight = Color(0xFF0088B8);
  static const Color seeding = Color(0xFF2EA043);
  static const Color seedingLight = Color(0xFF1A7F37);
  static const Color paused = Color(0xFFE06C4F);
  static const Color checking = Color(0xFFD29922);
  static const Color queued = Color(0xFF8B949E);
  static const Color error = Color(0xFFE5484D);
  static const Color metadata = Color(0xFF9E6ADE);

  // Dark text
  static const Color textPrimary = Color(0xFFE6EDF3);
  static const Color textSecondary = Color(0xFF8B949E);
  static const Color textMuted = Color(0xFF484F58);

  // Transfer tints
  static const Color upload = Color(0xFF3FB950);
  static const Color download = Color(0xFF00C8FF);

  // Light theme
  static const Color lightBackground = Color(0xFFF6F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFECEFF4);
  static const Color lightBorder = Color(0xFFD0D7DE);
  static const Color lightInputFill = Color(0xFFF0F3F6);
  static const Color lightTextPrimary = Color(0xFF1F2328);
  static const Color lightTextSecondary = Color(0xFF57606A);
  static const Color lightTextMuted = Color(0xFF8C959F);
}

// ─── Theme Extension for Semantic Colors ─────────────────────────────────────
@immutable
class TxColors extends ThemeExtension<TxColors> {
  final Color background;
  final Color surface;
  final Color surfaceVariant;
  final Color border;
  final Color inputFill;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color download;
  final Color upload;
  final Color seeding;
  final Color paused;
  final Color checking;
  final Color metadata;
  final Color error;

  const TxColors({
    required this.background,
    required this.surface,
    required this.surfaceVariant,
    required this.border,
    required this.inputFill,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.download,
    required this.upload,
    required this.seeding,
    required this.paused,
    required this.checking,
    required this.metadata,
    required this.error,
  });

  static const TxColors dark = TxColors(
    background: AppColors.background,
    surface: AppColors.surface,
    surfaceVariant: AppColors.surfaceVariant,
    border: AppColors.border,
    inputFill: AppColors.inputFill,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    download: AppColors.downloading,
    upload: AppColors.upload,
    seeding: AppColors.seeding,
    paused: AppColors.paused,
    checking: AppColors.checking,
    metadata: AppColors.metadata,
    error: AppColors.error,
  );

  static const TxColors light = TxColors(
    background: AppColors.lightBackground,
    surface: AppColors.lightSurface,
    surfaceVariant: AppColors.lightSurfaceVariant,
    border: AppColors.lightBorder,
    inputFill: AppColors.lightInputFill,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    download: AppColors.downloadingLight,
    upload: AppColors.seedingLight,
    seeding: AppColors.seedingLight,
    paused: AppColors.paused,
    checking: Color(0xFF9A6700),
    metadata: Color(0xFF8250DF),
    error: Color(0xFFCF222E),
  );

  @override
  TxColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceVariant,
    Color? border,
    Color? inputFill,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? download,
    Color? upload,
    Color? seeding,
    Color? paused,
    Color? checking,
    Color? metadata,
    Color? error,
  }) {
    return TxColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      border: border ?? this.border,
      inputFill: inputFill ?? this.inputFill,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      download: download ?? this.download,
      upload: upload ?? this.upload,
      seeding: seeding ?? this.seeding,
      paused: paused ?? this.paused,
      checking: checking ?? this.checking,
      metadata: metadata ?? this.metadata,
      error: error ?? this.error,
    );
  }

  @override
  TxColors lerp(ThemeExtension<TxColors>? other, double t) {
    if (other is! TxColors) return this;
    return TxColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      border: Color.lerp(border, other.border, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      download: Color.lerp(download, other.download, t)!,
      upload: Color.lerp(upload, other.upload, t)!,
      seeding: Color.lerp(seeding, other.seeding, t)!,
      paused: Color.lerp(paused, other.paused, t)!,
      checking: Color.lerp(checking, other.checking, t)!,
      metadata: Color.lerp(metadata, other.metadata, t)!,
      error: Color.lerp(error, other.error, t)!,
    );
  }
}

extension TxColorsX on BuildContext {
  TxColors get tx => Theme.of(this).extension<TxColors>() ?? TxColors.dark;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}

// ─── Theme ────────────────────────────────────────────────────────────────────
class AppTheme {
  static ThemeData dark() => _build(
        brightness: Brightness.dark,
        colors: TxColors.dark,
        primary: AppColors.accent,
        onPrimary: Colors.black,
      );

  static ThemeData light() => _build(
        brightness: Brightness.light,
        colors: TxColors.light,
        primary: AppColors.accentDark,
        onPrimary: Colors.white,
      );

  static ThemeData _build({
    required Brightness brightness,
    required TxColors colors,
    required Color primary,
    required Color onPrimary,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: colors.background,
      extensions: [colors],
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: primary,
        onPrimary: onPrimary,
        secondary: colors.seeding,
        onSecondary: Colors.white,
        error: colors.error,
        onError: Colors.white,
        surface: colors.surface,
        onSurface: colors.textPrimary,
        outline: colors.border,
        surfaceContainerHighest: colors.surfaceVariant,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: colors.surface,
        selectedItemColor: primary,
        unselectedItemColor: colors.textSecondary,
        showSelectedLabels: true,
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: colors.surface,
        selectedIconTheme: IconThemeData(color: primary),
        unselectedIconTheme: IconThemeData(color: colors.textSecondary),
        selectedLabelTextStyle: TextStyle(
          color: primary,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: colors.textSecondary,
          fontSize: 12,
        ),
        indicatorColor: primary.withValues(alpha: 0.14),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.border, width: 1),
        ),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.border),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colors.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: brightness == Brightness.dark
            ? AppColors.surfaceVariant
            : AppColors.lightTextPrimary,
        contentTextStyle: TextStyle(
          color: brightness == Brightness.dark
              ? AppColors.textPrimary
              : Colors.white,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
        elevation: 4,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.inputFill,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 2),
        ),
        labelStyle: TextStyle(color: colors.textSecondary),
        hintStyle: TextStyle(color: colors.textMuted),
      ),
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
      ),
      listTileTheme: ListTileThemeData(
        textColor: colors.textPrimary,
        iconColor: colors.textSecondary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return colors.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primary.withValues(alpha: 0.3);
          }
          return colors.border;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: primary,
        inactiveTrackColor: colors.border,
        thumbColor: primary,
        overlayColor: primary.withValues(alpha: 0.2),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colors.inputFill,
        selectedColor: primary.withValues(alpha: 0.18),
        labelStyle: TextStyle(color: colors.textPrimary, fontSize: 12),
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: colors.textSecondary,
        indicatorColor: primary,
        dividerColor: colors.border,
      ),
    );
  }
}

// ─── App Strings ─────────────────────────────────────────────────────────────
class AppStrings {
  static const String appName = 'TorrentX';
  static const String appVersion = '1.0.0';
  static const String torrents = 'Torrents';
  static const String search = 'Search';
  static const String rss = 'RSS';
  static const String settings = 'Settings';
  static const String addTorrent = 'Add Torrent';
  static const String magnetLink = 'Magnet Link';
  static const String torrentFile = '.torrent File';
  static const String pause = 'Pause';
  static const String resume = 'Resume';
  static const String recheck = 'Recheck';
  static const String remove = 'Remove';
  static const String removeWithFiles = 'Remove & Delete Files';
  static const String details = 'Details';
  static const String files = 'Files';
  static const String peers = 'Peers';
  static const String trackers = 'Trackers';
  static const String info = 'Info';
  static const String downloading = 'Downloading';
  static const String seeding = 'Seeding';
  static const String paused = 'Paused';
  static const String checking = 'Checking';
  static const String queued = 'Queued';
  static const String error = 'Error';
  static const String completed = 'Completed';
  static const String stream = 'Stream';
  static const String notificationTitle = 'TorrentX is running';
}
