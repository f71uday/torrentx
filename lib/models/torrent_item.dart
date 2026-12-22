import 'package:flutter/material.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../core/constants.dart';
import '../utils/formatter.dart';

/// Default torrent categories shown across filters, sheets, and RSS feeds.
const List<String> kDefaultCategories = [
  'Uncategorized',
  'Movies',
  'Music',
  'Software',
  'Games',
];

/// Standard libtorrent file download priorities.
class FilePriority {
  FilePriority._();

  static const int skip = 0;
  static const int low = 1;
  static const int normal = 4;
  static const int high = 7;

  static const List<int> all = [skip, low, normal, high];

  static String label(int priority) {
    switch (priority) {
      case skip:
        return 'Skip';
      case low:
        return 'Low';
      case high:
        return 'High';
      case normal:
      default:
        return 'Normal';
    }
  }
}

enum TorrentStatus {
  downloading,
  seeding,
  paused,
  checking,
  queued,
  finished,
  error,
  metadata,
  unknown,
}

enum TorrentFilter { all, downloading, seeding, paused, checking, error }

extension TorrentFilterX on TorrentFilter {
  String get label {
    switch (this) {
      case TorrentFilter.all:
        return 'All';
      case TorrentFilter.downloading:
        return 'Downloading';
      case TorrentFilter.seeding:
        return 'Seeding';
      case TorrentFilter.paused:
        return 'Paused';
      case TorrentFilter.checking:
        return 'Checking';
      case TorrentFilter.error:
        return 'Error';
    }
  }

  bool matches(TorrentInfo info) {
    final s = info.appStatus;
    switch (this) {
      case TorrentFilter.all:
        return true;
      case TorrentFilter.downloading:
        return s == TorrentStatus.downloading || s == TorrentStatus.metadata;
      case TorrentFilter.seeding:
        return s == TorrentStatus.seeding || s == TorrentStatus.finished;
      case TorrentFilter.paused:
        return s == TorrentStatus.paused;
      case TorrentFilter.checking:
        return s == TorrentStatus.checking || s == TorrentStatus.queued;
      case TorrentFilter.error:
        return s == TorrentStatus.error;
    }
  }
}

enum TorrentSort { name, progress, speed, size, status }

extension TorrentSortX on TorrentSort {
  String get label {
    switch (this) {
      case TorrentSort.name:
        return 'Name';
      case TorrentSort.progress:
        return 'Progress';
      case TorrentSort.speed:
        return 'Speed';
      case TorrentSort.size:
        return 'Size';
      case TorrentSort.status:
        return 'Status';
    }
  }
}

extension TorrentInfoX on TorrentInfo {
  TorrentStatus get appStatus {
    if (state == TorrentState.error) return TorrentStatus.error;
    if (isPaused) return TorrentStatus.paused;

    switch (state) {
      case TorrentState.downloading:
        return TorrentStatus.downloading;
      case TorrentState.seeding:
        return TorrentStatus.seeding;
      case TorrentState.finished:
        return TorrentStatus.finished;
      case TorrentState.checkingFiles:
      case TorrentState.checkingResume:
        return TorrentStatus.checking;
      case TorrentState.downloadingMetadata:
        return TorrentStatus.metadata;
      case TorrentState.allocating:
        return TorrentStatus.queued;
      case TorrentState.error:
        return TorrentStatus.error;
      case TorrentState.unknown:
        return TorrentStatus.unknown;
    }
  }

  String get statusLabel {
    switch (appStatus) {
      case TorrentStatus.downloading:
        return 'Downloading';
      case TorrentStatus.seeding:
        return 'Seeding';
      case TorrentStatus.finished:
        return 'Finished';
      case TorrentStatus.paused:
        return 'Paused';
      case TorrentStatus.checking:
        return 'Checking';
      case TorrentStatus.queued:
        return 'Queued';
      case TorrentStatus.metadata:
        return 'Getting Metadata…';
      case TorrentStatus.error:
        return 'Error';
      case TorrentStatus.unknown:
        return 'Unknown';
    }
  }

  Color statusColorFor(TxColors colors) {
    switch (appStatus) {
      case TorrentStatus.downloading:
        return colors.download;
      case TorrentStatus.seeding:
      case TorrentStatus.finished:
        return colors.seeding;
      case TorrentStatus.paused:
        return colors.paused;
      case TorrentStatus.checking:
        return colors.checking;
      case TorrentStatus.queued:
        return colors.textSecondary;
      case TorrentStatus.metadata:
        return colors.metadata;
      case TorrentStatus.error:
        return colors.error;
      case TorrentStatus.unknown:
        return colors.textMuted;
    }
  }

  Color get statusColor => statusColorFor(TxColors.dark);

  double get ratioValue {
    if (totalDone <= 0) return 0.0;
    return totalUploaded / totalDone;
  }

  String get formattedProgress => Formatter.formatProgress(progress);
  String get formattedSize => Formatter.formatBytes(totalWanted);
  String get formattedDownloaded => Formatter.formatBytes(totalDone);
  String get formattedUploaded => Formatter.formatBytes(totalUploaded);
  String get formattedDownloadRate => Formatter.formatSpeed(downloadRate);
  String get formattedUploadRate => Formatter.formatSpeed(uploadRate);

  String get etaString {
    if (progress >= 1.0 || isFinished) return 'Done';
    if (isPaused) return 'Paused';
    if (downloadRate <= 0) return '∞';
    final remaining = totalWanted - totalDone;
    if (remaining <= 0) return 'Done';
    final secs = (remaining / downloadRate).round();
    return Formatter.formatEta(secs);
  }

  String get ratio => Formatter.formatRatio(ratioValue);

  String get displayName {
    if (name.isEmpty) return 'Fetching metadata…';
    return name;
  }
}

/// Pure helper to filter, search, and sort torrent map entries.
List<MapEntry<int, TorrentInfo>> filterAndSortTorrents(
  Map<int, TorrentInfo> torrents, {
  TorrentFilter filter = TorrentFilter.all,
  TorrentSort sort = TorrentSort.name,
  bool ascending = true,
  String query = '',
  String? category,
  Map<int, String>? categoriesById,
}) {
  final q = query.trim().toLowerCase();
  final filterByCategory =
      category != null && category.isNotEmpty && category != 'All';
  final list = torrents.entries.where((entry) {
    if (!filter.matches(entry.value)) return false;
    if (filterByCategory) {
      final entryCategory = categoriesById?[entry.key] ?? 'Uncategorized';
      if (entryCategory != category) return false;
    }
    if (q.isNotEmpty && !entry.value.name.toLowerCase().contains(q)) {
      return false;
    }
    return true;
  }).toList();

  list.sort((a, b) {
    int cmp;
    switch (sort) {
      case TorrentSort.name:
        cmp = a.value.displayName
            .toLowerCase()
            .compareTo(b.value.displayName.toLowerCase());
        break;
      case TorrentSort.progress:
        cmp = a.value.progress.compareTo(b.value.progress);
        break;
      case TorrentSort.speed:
        cmp = (a.value.downloadRate + a.value.uploadRate)
            .compareTo(b.value.downloadRate + b.value.uploadRate);
        break;
      case TorrentSort.size:
        cmp = a.value.totalWanted.compareTo(b.value.totalWanted);
        break;
      case TorrentSort.status:
        cmp = a.value.appStatus.index.compareTo(b.value.appStatus.index);
        break;
    }
    return ascending ? cmp : -cmp;
  });

  return list;
}

/// Persisted record so added torrents survive app restarts.
class SavedTorrentRecord {
  final String key;
  final String? magnetUri;
  final String? torrentFilePath;
  final String savePath;
  final bool isPaused;
  final int addedAtMs;
  final String? displayName;
  final String category;
  final Map<int, int> filePriorities;
  final String? infoHash;

  const SavedTorrentRecord({
    required this.key,
    this.magnetUri,
    this.torrentFilePath,
    required this.savePath,
    this.isPaused = false,
    required this.addedAtMs,
    this.displayName,
    this.category = 'Uncategorized',
    this.filePriorities = const {},
    this.infoHash,
  });

  SavedTorrentRecord copyWith({
    bool? isPaused,
    String? displayName,
    String? savePath,
    String? category,
    Map<int, int>? filePriorities,
    String? infoHash,
  }) =>
      SavedTorrentRecord(
        key: key,
        magnetUri: magnetUri,
        torrentFilePath: torrentFilePath,
        savePath: savePath ?? this.savePath,
        isPaused: isPaused ?? this.isPaused,
        addedAtMs: addedAtMs,
        displayName: displayName ?? this.displayName,
        category: category ?? this.category,
        filePriorities: filePriorities ?? this.filePriorities,
        infoHash: infoHash ?? this.infoHash,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'magnetUri': magnetUri,
        'torrentFilePath': torrentFilePath,
        'savePath': savePath,
        'isPaused': isPaused,
        'addedAtMs': addedAtMs,
        'displayName': displayName,
        'category': category,
        'filePriorities':
            filePriorities.map((k, v) => MapEntry(k.toString(), v)),
        'infoHash': infoHash,
      };

  factory SavedTorrentRecord.fromJson(Map<String, dynamic> json) {
    final rawCategory = json['category'] as String?;
    final category = (rawCategory != null && rawCategory.trim().isNotEmpty)
        ? rawCategory.trim()
        : 'Uncategorized';

    final Map<int, int> priorities = {};
    final rawPriorities = json['filePriorities'];
    if (rawPriorities is Map) {
      for (final entry in rawPriorities.entries) {
        final index = int.tryParse(entry.key.toString());
        final rawValue = entry.value;
        final value = rawValue is num ? rawValue.toInt() : null;
        if (index != null && value != null) {
          priorities[index] = value;
        }
      }
    }

    return SavedTorrentRecord(
      key: json['key'] as String,
      magnetUri: json['magnetUri'] as String?,
      torrentFilePath: json['torrentFilePath'] as String?,
      savePath: (json['savePath'] as String?) ?? '',
      isPaused: (json['isPaused'] as bool?) ?? false,
      addedAtMs: (json['addedAtMs'] as int?) ?? 0,
      displayName: json['displayName'] as String?,
      category: category,
      filePriorities: Map.unmodifiable(priorities),
      infoHash: json['infoHash'] as String?,
    );
  }
}
