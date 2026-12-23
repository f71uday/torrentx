import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';

/// Platform helpers for opening downloaded files/folders, sharing, and copying.
class FileActions {
  FileActions._();

  /// Normalizes a filesystem path for Windows tools (`explorer.exe`).
  @visibleForTesting
  static String normalizeWindowsPath(String path) =>
      path.trim().replaceAll('/', '\\');

  /// Builds arguments for `explorer.exe`. Keeps `/select,` and the normalized
  /// target path separate so Dart passes paths with spaces safely without a
  /// shell.
  @visibleForTesting
  static List<String> buildWindowsExplorerArgs(
    String path, {
    bool select = false,
  }) {
    final normalized = normalizeWindowsPath(path);
    return select ? ['/select,', normalized] : [normalized];
  }

  /// Resolves the target directory when [folderPath] is empty and
  /// [revealFilePath] is provided.
  @visibleForTesting
  static String resolveFolderTarget(
    String folderPath, {
    String? revealFilePath,
  }) {
    final trimmedFolder = folderPath.trim();
    if (trimmedFolder.isNotEmpty) return trimmedFolder;
    final trimmedReveal = revealFilePath?.trim() ?? '';
    if (trimmedReveal.isNotEmpty) return File(trimmedReveal).parent.path;
    return '';
  }

  static bool _isExplorerSuccess(ProcessResult result) {
    // explorer.exe frequently exits with code 1 even when opening succeeds.
    if (result.exitCode == 0) return true;
    return result.exitCode == 1 && result.stderr.toString().trim().isEmpty;
  }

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
        final normalized = normalizeWindowsPath(trimmed);
        if (!await File(normalized).exists() &&
            !await Directory(normalized).exists()) {
          return 'File not found on disk.';
        }
        final result = await Process.run(
          'explorer',
          buildWindowsExplorerArgs(normalized),
        );
        if (_isExplorerSuccess(result)) return null;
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
  /// [revealFilePath] on macOS and Windows.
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
        final target = resolveFolderTarget(
          trimmedFolder,
          revealFilePath: trimmedReveal,
        );
        if (target.isEmpty || !await Directory(target).exists()) {
          return 'Folder does not exist on disk.';
        }
        final result = await Process.run('xdg-open', [target]);
        if (result.exitCode == 0) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open folder.';
      }
      if (Platform.isWindows) {
        if (trimmedReveal != null && trimmedReveal.isNotEmpty) {
          final revealNormalized = normalizeWindowsPath(trimmedReveal);
          if (await File(revealNormalized).exists()) {
            final result = await Process.run(
              'explorer',
              buildWindowsExplorerArgs(revealNormalized, select: true),
            );
            if (_isExplorerSuccess(result)) return null;
            final err = result.stderr.toString().trim();
            return err.isNotEmpty
                ? err
                : 'Could not reveal file in File Explorer.';
          }
        }
        final target = resolveFolderTarget(
          trimmedFolder,
          revealFilePath: trimmedReveal,
        );
        final targetNormalized = normalizeWindowsPath(target);
        if (targetNormalized.isEmpty ||
            !await Directory(targetNormalized).exists()) {
          return 'Folder does not exist on disk.';
        }
        final result = await Process.run(
          'explorer',
          buildWindowsExplorerArgs(targetNormalized),
        );
        if (_isExplorerSuccess(result)) return null;
        final err = result.stderr.toString().trim();
        return err.isNotEmpty ? err : 'Could not open folder.';
      }
      final target = resolveFolderTarget(
        trimmedFolder,
        revealFilePath: trimmedReveal,
      );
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
