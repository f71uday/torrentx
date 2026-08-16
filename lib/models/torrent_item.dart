import 'package:flutter/material.dart';
import 'package:libtorrent_flutter/libtorrent_flutter.dart';
import '../core/constants.dart';
import '../utils/formatter.dart';

enum TorrentStatus { downloading, seeding, paused, checking, queued, error, metadata, unknown }

extension TorrentInfoX on TorrentInfo {
  TorrentStatus get appStatus {
    switch (state) {
      case TorrentState.downloading:
        return TorrentStatus.downloading;
      case TorrentState.seeding:
        return TorrentStatus.seeding;
      case TorrentState.paused:
        return TorrentStatus.paused;
      case TorrentState.checkingFiles:
      case TorrentState.checkingResumeData:
        return TorrentStatus.checking;
      case TorrentState.downloadingMetadata:
        return TorrentStatus.metadata;
      case TorrentState.allocating:
        return TorrentStatus.queued;
      default:
        return TorrentStatus.unknown;
    }
  }

  String get statusLabel {
    switch (appStatus) {
      case TorrentStatus.downloading:
        return 'Downloading';
      case TorrentStatus.seeding:
        return 'Seeding';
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

  Color get statusColor {
    switch (appStatus) {
      case TorrentStatus.downloading:
        return AppColors.downloading;
      case TorrentStatus.seeding:
        return AppColors.seeding;
      case TorrentStatus.paused:
        return AppColors.paused;
      case TorrentStatus.checking:
        return AppColors.checking;
      case TorrentStatus.queued:
        return AppColors.queued;
      case TorrentStatus.metadata:
        return AppColors.metadata;
      case TorrentStatus.error:
        return AppColors.error;
      case TorrentStatus.unknown:
        return AppColors.textMuted;
    }
  }

  String get formattedProgress => Formatter.formatProgress(progress);
  String get formattedSize => Formatter.formatBytes(totalWanted);
  String get formattedDownloaded => Formatter.formatBytes(totalDone);
  String get formattedDownloadRate => Formatter.formatSpeed(downloadRate);
  String get formattedUploadRate => Formatter.formatSpeed(uploadRate);

  String get etaString {
    if (progress >= 1.0) return 'Done';
    if (downloadRate <= 0) return '∞';
    final remaining = totalWanted - totalDone;
    final secs = (remaining / downloadRate).round();
    return Formatter.formatEta(secs);
  }

  String get ratio {
    if (totalDone == 0) return '0.000';
    final r = totalUpload / totalDone;
    return Formatter.formatRatio(r);
  }

  String get displayName {
    if (name.isEmpty) return 'Loading…';
    return name;
  }
}
