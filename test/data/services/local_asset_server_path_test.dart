import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;
  late int port;

  String facts(String user) =>
      p.join(root.path, 'workspace', '_$user', 'Facts');

  Future<({int status, String body})> get(String target,
      {String? token}) async {
    final socket = await Socket.connect(InternetAddress.loopbackIPv4, port);
    // A raw request: HttpClient would normalize the path first.
    socket.write(
      'GET $target?token=${token ?? LocalAssetServer.accessToken} HTTP/1.1\r\n'
      'Host: 127.0.0.1\r\nConnection: close\r\n\r\n',
    );
    final raw = utf8.decode([await for (final chunk in socket) ...chunk]);
    final split = raw.indexOf('\r\n\r\n');
    return (
      status: int.parse(raw.split(' ')[1]),
      body: raw.substring(split + 4),
    );
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({'user_id': 'ana'});
    root = await Directory.systemTemp.createTemp('asset_server_path_');
    for (final user in ['ana', 'bia']) {
      await Directory(p.join(facts(user), 'assets', 'sub'))
          .create(recursive: true);
      await File(p.join(facts(user), 'assets', 'same.txt'))
          .writeAsString('asset of $user');
      await File(p.join(facts(user), 'diary.md')).writeAsString('SECRET');
    }
    await File(p.join(root.path, 'outside.txt')).writeAsString('SECRET');
    port = await LocalAssetServer.startServer(dataRoot: root.path);
  });

  tearDown(() async {
    await LocalAssetServer.stopServer();
    await root.delete(recursive: true);
  });

  test('serves assets of the active account, with any valid name', () async {
    const names = ['same.txt', 'sub/note.txt', 'ação 100% #1.txt', 'a..b.txt'];
    for (final name in names) {
      await File(p.join(facts('ana'), 'assets', name))
          .writeAsString('ok $name');
      final encoded = name.split('/').map(Uri.encodeComponent).join('/');
      final response = await get('/assets/ana/$encoded');
      expect(response.status, 200, reason: name);
      expect(response.body, contains('ok $name'));
    }
  });

  for (final target in [
    '/assets/ana/..%2fdiary.md',
    '/assets/ana/..%5cdiary.md',
    '/assets/ana/sub/..%2f..%2fdiary.md',
    '/assets/ana/%252e%252e/diary.md',
    '/assets/ana/%2e%2e/diary.md',
    '/assets/ana/..%2f..%2f..%2f_bia%2fFacts%2fdiary.md',
    '/assets/ana/..%2f..%2f..%2f..%2foutside.txt',
    '/assets/ana%2f..%2f_bia/same.txt',
    '/assets/bia/same.txt',
  ]) {
    test('refuses $target', () async {
      final response = await get(target);
      expect(response.status, anyOf(403, 404));
      expect(response.body, isNot(contains('SECRET')));
      expect(response.body, isNot(contains('asset of')));
    });
  }

  test('follows the active account after a switch', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_id', 'bia');

    expect((await get('/assets/ana/same.txt')).status, 403);
    expect((await get('/assets/bia/same.txt')).body, contains('asset of bia'));
  });

  test('refuses a link that leaves the asset directory', () async {
    final link = Link(p.join(facts('ana'), 'assets', 'link.txt'));
    try {
      await link.create(p.join(facts('ana'), 'diary.md'));
    } on FileSystemException {
      markTestSkipped('This host cannot create symbolic links');
      return;
    }
    final response = await get('/assets/ana/link.txt');
    expect(response.status, 403);
    expect(response.body, isNot(contains('SECRET')));
  });

  test('never logs the access token', () async {
    final previousLevel = Logger.root.level;
    Logger.root.level = Level.ALL;
    final messages = <String>[];
    final subscription =
        Logger.root.onRecord.listen((record) => messages.add(record.message));
    addTearDown(() {
      Logger.root.level = previousLevel;
      return subscription.cancel();
    });
    await LocalAssetServer.stopServer();
    port = await LocalAssetServer.startServer(dataRoot: root.path);
    await get('/assets/ana/same.txt');
    expect((await get('/assets/ana/same.txt', token: 'guess')).status, 403);

    expect(messages, isNotEmpty);
    expect(
      messages.where((message) =>
          message.contains(LocalAssetServer.accessToken!) ||
          message.contains('guess')),
      isEmpty,
    );
  });
}
