import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pdfrx/pdfrx.dart';

/// Every test gets an in-memory keystore; the real one is a platform channel.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FlutterSecureStorage.setMockInitialValues({});
  _usePdfiumBuiltForTests();
  await testMain();
}

/// `flutter test` builds PDFium as a native asset and records its absolute path
/// in build/native_assets/<os>/native_assets.json. Only Windows also puts that
/// folder on the loader path, so on Linux pdfium_dart cannot find libpdfium.so
/// and every PDF fails to open. Point pdfrx at the file the build produced.
void _usePdfiumBuiltForTests() {
  final osName = Platform.isMacOS ? 'macOS' : Platform.operatingSystem;
  final manifest = File('build/native_assets/$osName/native_assets.json');
  if (!manifest.existsSync()) return;
  final targets =
      (jsonDecode(manifest.readAsStringSync()) as Map)['native-assets'] as Map;
  for (final assets in targets.values) {
    final entry = (assets as Map)['package:pdfium_dart/libpdfium'] as List?;
    if (entry != null && entry[0] == 'absolute') {
      Pdfrx.pdfiumModulePath ??= entry[1] as String;
      return;
    }
  }
}
