import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

/// Platform helpers for opening downloaded files/folders, sharing, and copying.
class FileActions {
  FileActions._();

  /// Opens [path] with the system default application.
  /// Returns `null` on success, or a user-friendly error message on failure.
  static Future<String?> openFile(String path) async {
    final trimmed = path.trim();
    if (trimmed.isEmpty) {
      return 'File path is empty.';
    }
    if (kIsWeb) {
      return 'Opening files is not supported on web.';
    }
    try {
      if (Platform.isMacOS) {
        if (!await File(trimmed).exists() && !await Directory(trimmed).exists()) {
          return 'File not found on disk.';
        }
        final result = await Process.run('open', [trimmed]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open file.';
      }
      if (Platform.isLinux) {
        if (!await File(trimmed).exists() && !await Directory(trimmed).exists()) {
          return 'File not found on disk.';
        }
        final result = await Process.run('xdg-open', [trimmed]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open file.';
      }
      if (Platform.isWindows) {
        if (!await File(trimmed).exists() && !await Directory(trimmed).exists()) {
          return 'File not found on disk.';
        }
        final result = await Process.run('explorer', [trimmed]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open file.';
      }
      final result = await OpenFilex.open(trimmed);
      if (result.type == ResultType.done) return null;
      return result.message.isNotEmpty
          ? result.message
          : 'Could not open file (${result.type.name}).';
    } catch (e) {
      return 'Failed to open file: $e';
    }
  }

  /// Opens [folderPath] in the OS file manager, optionally revealing
  /// [revealFilePath] on macOS.
  /// Returns `null` on success, or a user-friendly error message on failure.
  static Future<String?> openFolder(
    String folderPath, {
    String? revealFilePath,
  }) async {
    final trimmedFolder = folderPath.trim();
    final trimmedReveal = revealFilePath?.trim();
    if (trimmedFolder.isEmpty &&
        (trimmedReveal == null || trimmedReveal.isEmpty)) {
      return 'Folder path is empty.';
    }
    if (kIsWeb) {
      return 'Opening folders is not supported on web.';
    }
    try {
      if (Platform.isMacOS) {
        if (trimmedReveal != null &&
            trimmedReveal.isNotEmpty &&
            await File(trimmedReveal).exists()) {
          final result = await Process.run('open', ['-R', trimmedReveal]);
          if (result.exitCode == 0) return null;
          final err = result.stderr.toString().trim();
          return err.isNotEmpty ? err : 'Could not reveal file in Finder.';
        }
        if (trimmedFolder.isEmpty || !await Directory(trimmedFolder).exists()) {
          return 'Folder does not exist on disk.';
        }
        final result = await Process.run('open', [trimmedFolder]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open folder.';
      }
      if (Platform.isLinux) {
        if (trimmedFolder.isEmpty || !await Directory(trimmedFolder).exists()) {
          return 'Folder does not exist on disk.';
        }
        final result = await Process.run('xdg-open', [trimmedFolder]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open folder.';
      }
      if (Platform.isWindows) {
        if (trimmedFolder.isEmpty || !await Directory(trimmedFolder).exists()) {
          return 'Folder does not exist on disk.';
        }
        final result = await Process.run('explorer', [trimmedFolder]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open folder.';
      }
      final target = trimmedFolder.isNotEmpty
          ? trimmedFolder
          : File(trimmedReveal!).parent.path;
      final result = await OpenFilex.open(target);
      if (result.type == ResultType.done) return null;
      return result.message.isNotEmpty
          ? result.message
          : 'Could not open folder (${result.type.name}).';
    } catch (e) {
      return 'Failed to open folder: $e';
    }
  }

  /// Opens the native share sheet for [magnetUri].
  static Future<void> shareMagnet(String magnetUri, {String? subject}) async {
    await Share.share(magnetUri, subject: subject);
  }

  /// Copies [text] to the system clipboard.
  static Future<void> copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
  }
}
