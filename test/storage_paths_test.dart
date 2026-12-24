import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:torrentx/core/storage_paths.dart';

void main() {
  group('StoragePaths', () {
    test('androidPublicDownloadsPath points to system Download folder', () {
      expect(
        StoragePaths.androidPublicDownloadsPath,
        equals('/storage/emulated/0/Download'),
      );
    });

    test('isDirectoryWritable returns false for empty path', () async {
      expect(await StoragePaths.isDirectoryWritable('   '), isFalse);
    });

    test('isDirectoryWritable creates missing dir and cleans probe file',
        () async {
      final tempRoot =
          await Directory.systemTemp.createTemp('torrentx_storage_test_');
      addTearDown(() async {
        if (await tempRoot.exists()) {
          await tempRoot.delete(recursive: true);
        }
      });

      final target =
          '${tempRoot.path}${Platform.pathSeparator}nested${Platform.pathSeparator}downloads';
      expect(await StoragePaths.isDirectoryWritable(target), isTrue);
      expect(await Directory(target).exists(), isTrue);
      expect(await Directory(target).list().isEmpty, isTrue);
    });
  });
}
