import 'package:flutter/material.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../core/constants.dart';
import '../utils/formatter.dart';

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
}) {
  final q = query.trim().toLowerCase();
  final list = torrents.entries.where((entry) {
    if (!filter.matches(entry.value)) return false;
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

  const SavedTorrentRecord({
    required this.key,
    this.magnetUri,
    this.torrentFilePath,
    required this.savePath,
    this.isPaused = false,
    required this.addedAtMs,
    this.displayName,
  });

  SavedTorrentRecord copyWith({
    bool? isPaused,
    String? displayName,
    String? savePath,
  }) =>
      SavedTorrentRecord(
        key: key,
        magnetUri: magnetUri,
        torrentFilePath: torrentFilePath,
        savePath: savePath ?? this.savePath,
        isPaused: isPaused ?? this.isPaused,
        addedAtMs: addedAtMs,
        displayName: displayName ?? this.displayName,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'magnetUri': magnetUri,
        'torrentFilePath': torrentFilePath,
        'savePath': savePath,
        'isPaused': isPaused,
        'addedAtMs': addedAtMs,
        'displayName': displayName,
      };

  factory SavedTorrentRecord.fromJson(Map<String, dynamic> json) =>
      SavedTorrentRecord(
        key: json['key'] as String,
        magnetUri: json['magnetUri'] as String?,
        torrentFilePath: json['torrentFilePath'] as String?,
        savePath: (json['savePath'] as String?) ?? '',
        isPaused: (json['isPaused'] as bool?) ?? false,
        addedAtMs: (json['addedAtMs'] as int?) ?? 0,
        displayName: json['displayName'] as String?,
      );
}
