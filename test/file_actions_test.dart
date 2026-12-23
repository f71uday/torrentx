import 'package:flutter_test/flutter_test.dart';
import 'package:torrentx/utils/file_actions.dart';

void main() {
  group('FileActions helpers', () {
    test('normalizeWindowsPath converts forward slashes and trims whitespace', () {
      expect(
        FileActions.normalizeWindowsPath('  C:/Users/Alice/Downloads/My File.mkv  '),
        r'C:\Users\Alice\Downloads\My File.mkv',
      );
      expect(
        FileActions.normalizeWindowsPath(r'D:\Media\Show\ep01.mp4'),
        r'D:\Media\Show\ep01.mp4',
      );
    });

    test('buildWindowsExplorerArgs separates /select, and path for spaces', () {
      expect(
        FileActions.buildWindowsExplorerArgs(
          'C:/Users/Alice/My Folder/video file.mkv',
          select: true,
        ),
        ['/select,', r'C:\Users\Alice\My Folder\video file.mkv'],
      );
      expect(
        FileActions.buildWindowsExplorerArgs(
          'C:/Users/Alice/My Folder',
        ),
        [r'C:\Users\Alice\My Folder'],
      );
    });

    test('resolveFolderTarget prefers folderPath and falls back to reveal parent', () {
      expect(
        FileActions.resolveFolderTarget(
          '/tmp/downloads',
          revealFilePath: '/other/file.iso',
        ),
        '/tmp/downloads',
      );
      expect(
        FileActions.resolveFolderTarget(
          '   ',
          revealFilePath: '/tmp/downloads/ubuntu.iso',
        ),
        '/tmp/downloads',
      );
      expect(FileActions.resolveFolderTarget('  ', revealFilePath: ''), '');
    });

    test('openFile and openFolder reject empty paths cleanly', () async {
      expect(await FileActions.openFile('   '), 'File path is empty.');
      expect(await FileActions.openFolder('  '), 'Folder path is empty.');
      expect(
        await FileActions.openFolder('  ', revealFilePath: '  '),
        'Folder path is empty.',
      );
    });
  });
}
