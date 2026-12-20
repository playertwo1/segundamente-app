import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/model/chat_events.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/file_import_service.dart';
import 'package:memex/ui/settings/view_models/data_import_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  test('pickAndImport is blocked while queueing processing is active',
      () async {
    var pickCalls = 0;
    final sendController = StreamController<ChatEvent>();
    final router = _FakeMemexRouter(
      onSendMessage: () => sendController.stream,
    );
    final viewModel = DataImportViewModel(
      router: router,
      pickFiles: () async {
        pickCalls++;
        return ['/tmp/note.md'];
      },
    );

    final queueingFuture = viewModel.startSuperAgentProcessing(
      _sampleResult,
      const ImportProcessingOptions(processKnowledgeBase: true),
    );
    await Future<void>.delayed(Duration.zero);

    expect(viewModel.isQueueingProcessing, isTrue);
    expect(viewModel.isBusy, isTrue);

    final overlappingImport = await viewModel.pickAndImport();
    expect(overlappingImport, isNull);
    expect(pickCalls, 0);

    sendController.add(ChatSessionCreatedEvent('session-1'));
    expect(await queueingFuture, isTrue);
    expect(viewModel.isQueueingProcessing, isFalse);
    expect(viewModel.isBusy, isFalse);

    await sendController.close();
    viewModel.dispose();
  });

  test('startSuperAgentProcessing captures stream error and supports retry',
      () async {
    var sendCalls = 0;
    final router = _FakeMemexRouter(
      onSendMessage: () {
        sendCalls++;
        if (sendCalls == 1) {
          return Stream<ChatEvent>.error(Exception('dispatch boom'));
        }
        return Stream<ChatEvent>.value(ChatSessionCreatedEvent('session-2'));
      },
    );
    final viewModel = DataImportViewModel(router: router);

    final firstAttempt = await viewModel.startSuperAgentProcessing(
      _sampleResult,
      const ImportProcessingOptions(processTimelineCards: true),
    );

    expect(firstAttempt, isFalse);
    expect(viewModel.isQueueingProcessing, isFalse);
    expect(viewModel.errorMessage, contains('dispatch boom'));
    expect(viewModel.canRetryProcessing, isTrue);

    final retryAttempt = await viewModel.retrySuperAgentProcessing();

    expect(retryAttempt, isTrue);
    expect(viewModel.errorMessage, isNull);
    expect(viewModel.canRetryProcessing, isFalse);
    expect(sendCalls, 2);

    viewModel.dispose();
  });

  test(
      'startSuperAgentProcessing captures ChatErrorEvent and clearError resets',
      () async {
    final router = _FakeMemexRouter(
      onSendMessage: () => Stream<ChatEvent>.value(
        ChatErrorEvent(
          'turn-1',
          'raw error',
          userMessage: 'Agent unavailable',
        ),
      ),
    );
    final viewModel = DataImportViewModel(router: router);

    final queued = await viewModel.startSuperAgentProcessing(
      _sampleResult,
      const ImportProcessingOptions(processKnowledgeBase: true),
    );

    expect(queued, isFalse);
    expect(viewModel.errorMessage, 'Agent unavailable');
    expect(viewModel.canRetryProcessing, isTrue);

    viewModel.clearError();

    expect(viewModel.errorMessage, isNull);
    expect(viewModel.canRetryProcessing, isFalse);

    viewModel.dispose();
  });

  test('delayed ChatErrorEvent after session created surfaces errorMessage',
      () async {
    final controller = StreamController<ChatEvent>();
    final router = _FakeMemexRouter(
      onSendMessage: () => controller.stream,
    );
    final viewModel = DataImportViewModel(router: router);

    final queueingFuture = viewModel.startSuperAgentProcessing(
      _sampleResult,
      const ImportProcessingOptions(processKnowledgeBase: true),
    );
    await Future<void>.delayed(Duration.zero);

    controller.add(ChatSessionCreatedEvent('session-3'));
    expect(await queueingFuture, isTrue);
    expect(viewModel.errorMessage, isNull);

    controller.add(
      ChatErrorEvent(
        'turn-2',
        'enqueue failed',
        userMessage: 'Failed to enqueue turn',
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(viewModel.errorMessage, 'Failed to enqueue turn');
    expect(viewModel.canRetryProcessing, isTrue);

    await controller.close();
    viewModel.dispose();
  });
}

class _FakeMemexRouter extends Fake implements MemexRouter {
  _FakeMemexRouter({
    required this.onSendMessage,
  });

  final Stream<ChatEvent> Function() onSendMessage;

  @override
  Future<Result<List<Map<String, dynamic>>>> fetchChatSessions({
    String? agentName,
    int? limit,
  }) async {
    return const Ok([
      {'scene': 'super_agent_home', 'session_id': 'super-1'},
    ]);
  }

  @override
  Stream<ChatEvent> sendMessage(
    String message, {
    String? sessionId,
    String? turnId,
    String? agentName = 'memex_agent',
    String? scene = 'assistant',
    String? sceneId,
    List<Map<String, String>>? refs,
    List<XFile> images = const [],
    Map<String, String>? imageOriginalFilenames,
    List<Map<String, String>> files = const [],
    bool isQuickQuery = false,
    String runMode = 'auto',
  }) {
    return onSendMessage();
  }
}

const _sampleResult = FileImportResult(
  sourceName: 'my-export',
  settingsRelativeDirectoryPath: 'Imported/my-export',
  workspaceRelativeDirectoryPath: '_UserSettings/Imported/my-export',
  absoluteDirectoryPath: '/tmp/workspace/_UserSettings/Imported/my-export',
  files: [
    ImportedFileRecord(
      relativePath: '_UserSettings/Imported/my-export/a.md',
      sizeBytes: 4,
    ),
  ],
  renamedConflictCount: 0,
  skippedUnsafeArchiveEntries: 0,
);
