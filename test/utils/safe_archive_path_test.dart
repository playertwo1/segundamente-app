import 'package:flutter_test/flutter_test.dart';
import 'package:memex/utils/safe_archive_path.dart';
import 'package:path/path.dart' as p;

void main() {
  final root = p.absolute('skills');

  test('entries inside the folder keep their place', () {
    expect(safeArchivePath(root, 'a/SKILL.md'), p.join(root, 'a', 'SKILL.md'));
    expect(safeArchivePath(root, 'a/../b.md'), p.join(root, 'b.md'));
  });

  test('entries that leave the folder are refused', () {
    for (final name in [
      '../outside.md',
      'a/../../outside.md',
      r'..\outside.md',
      '/etc/passwd',
      r'C:\outside.md',
    ]) {
      expect(
        () => safeArchivePath(root, name),
        throwsFormatException,
        reason: name,
      );
    }
  });
}
