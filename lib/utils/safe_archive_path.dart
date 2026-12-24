import 'package:path/path.dart' as p;

/// Where the archive entry [name] lands inside [root]. Throws when the entry
/// would escape it (`../`, an absolute path or a drive letter).
String safeArchivePath(String root, String name) {
  final entry = name.replaceAll('\\', '/');
  final base = p.normalize(p.absolute(root));
  final target = p.normalize(p.join(base, entry));
  if (p.posix.isAbsolute(entry) ||
      RegExp(r'^[A-Za-z]:').hasMatch(entry) ||
      (target != base && !p.isWithin(base, target))) {
    throw FormatException('archive entry outside the target folder', name);
  }
  return target;
}
