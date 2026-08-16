class Formatter {
  /// Format bytes into human-readable string (B, KB, MB, GB, TB)
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    int i = 0;
    double value = bytes.toDouble();
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }
    if (i == 0) return '${value.toStringAsFixed(0)} ${units[i]}';
    return '${value.toStringAsFixed(value < 10 ? 2 : 1)} ${units[i]}';
  }

  /// Format bytes/sec into human-readable speed
  static String formatSpeed(int bytesPerSec) {
    if (bytesPerSec <= 0) return '0 B/s';
    const units = ['B/s', 'KB/s', 'MB/s', 'GB/s'];
    int i = 0;
    double value = bytesPerSec.toDouble();
    while (value >= 1024 && i < units.length - 1) {
      value /= 1024;
      i++;
    }
    if (i == 0) return '${value.toStringAsFixed(0)} ${units[i]}';
    return '${value.toStringAsFixed(1)} ${units[i]}';
  }

  /// Format seconds into human-readable ETA (e.g., "2h 15m", "45s")
  static String formatEta(int seconds) {
    if (seconds < 0 || seconds > 365 * 24 * 3600) return '∞';
    if (seconds == 0) return '0s';

    final d = seconds ~/ 86400;
    final h = (seconds % 86400) ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;

    if (d > 0) return '${d}d ${h}h';
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  /// Format a ratio (e.g., 1.23)
  static String formatRatio(double ratio) {
    if (ratio < 0) return '∞';
    return ratio.toStringAsFixed(3);
  }

  /// Format progress as percentage string
  static String formatProgress(double progress) {
    return '${(progress * 100).toStringAsFixed(1)}%';
  }

  /// Format DateTime to relative string
  static String formatDate(DateTime? dt) {
    if (dt == null) return '-';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays > 7) {
      return '${dt.day}/${dt.month}/${dt.year}';
    }
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'just now';
  }
}
