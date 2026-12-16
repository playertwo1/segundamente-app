import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:memex/ui/main_screen/widgets/backup_intent_handler.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:share_handler/share_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShareHandlerPlatform extends ShareHandlerPlatform {
  _FakeShareHandlerPlatform({this.initialMedia});

  SharedMedia? initialMedia;
  bool resetCalled = false;
  final StreamController<SharedMedia> controller =
      StreamController<SharedMedia>.broadcast();

  @override
  Future<SharedMedia?> getInitialSharedMedia() async => initialMedia;

  @override
  Future<void> resetInitialSharedMedia() async {
    resetCalled = true;
    initialMedia = null;
  }

  @override
  Stream<SharedMedia> get sharedMediaStream => controller.stream;

  Future<void> close() => controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  test('routes initial and streamed ACTION_VIEW .memex paths', () async {
    final received = <String>[];
    final pathStream = StreamController<String>.broadcast();
    final shareHandler = _FakeShareHandlerPlatform();
    addTearDown(() async {
      await pathStream.close();
      await shareHandler.close();
    });

    final handler = BackupIntentHandler(
      logger: Logger('BackupIntentHandlerTest'),
      scaffoldMessengerKey: GlobalKey<ScaffoldMessengerState>(),
      onBackupFileShared: (path) async => received.add(path),
      consumeInitialBackupPath: () async => 'file:///tmp/initial.memex',
      backupPathStream: pathStream.stream,
      shareHandler: shareHandler,
    )..init();
    addTearDown(handler.dispose);

    await Future<void>.delayed(Duration.zero);
    expect(received, [Uri.parse('file:///tmp/initial.memex').toFilePath()]);

    pathStream.add('/tmp/streamed.memex');
    await Future<void>.delayed(Duration.zero);
    expect(received, [
      Uri.parse('file:///tmp/initial.memex').toFilePath(),
      '/tmp/streamed.memex',
    ]);
  });

  test(
    'routes initial shared .memex attachment and resets initial media',
    () async {
      final received = <String>[];
      final shareHandler = _FakeShareHandlerPlatform(
        initialMedia: SharedMedia(
          attachments: [
            SharedAttachment(
              path: 'file:///tmp/shared_backup.memex',
              type: SharedAttachmentType.file,
            ),
          ],
        ),
      );
      addTearDown(shareHandler.close);

      final handler = BackupIntentHandler(
        logger: Logger('BackupIntentHandlerTest'),
        scaffoldMessengerKey: GlobalKey<ScaffoldMessengerState>(),
        onBackupFileShared: (path) async => received.add(path),
        consumeInitialBackupPath: () async => null,
        backupPathStream: const Stream.empty(),
        shareHandler: shareHandler,
      )..init();
      addTearDown(handler.dispose);

      await Future<void>.delayed(Duration.zero);
      expect(received, [
        Uri.parse('file:///tmp/shared_backup.memex').toFilePath(),
      ]);
      expect(shareHandler.resetCalled, isTrue);
    },
  );

  test(
    'ignores non-memex shared attachments without resetting initial media',
    () async {
      final received = <String>[];
      final shareHandler = _FakeShareHandlerPlatform(
        initialMedia: SharedMedia(
          content: 'hello',
          attachments: [
            SharedAttachment(
              path: '/tmp/report.pdf',
              type: SharedAttachmentType.file,
            ),
          ],
        ),
      );
      addTearDown(shareHandler.close);

      final handler = BackupIntentHandler(
        logger: Logger('BackupIntentHandlerTest'),
        scaffoldMessengerKey: GlobalKey<ScaffoldMessengerState>(),
        onBackupFileShared: (path) async => received.add(path),
        consumeInitialBackupPath: () async => null,
        backupPathStream: const Stream.empty(),
        shareHandler: shareHandler,
      )..init();
      addTearDown(handler.dispose);

      await Future<void>.delayed(Duration.zero);
      expect(received, isEmpty);
      expect(shareHandler.resetCalled, isFalse);

      shareHandler.controller.add(
        SharedMedia(
          attachments: [
            SharedAttachment(
              path: '/tmp/later.memex',
              type: SharedAttachmentType.file,
            ),
          ],
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(received, ['/tmp/later.memex']);
    },
  );
}
