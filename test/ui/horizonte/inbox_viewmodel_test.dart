import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/repositories/persona_chat_repository.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/data/services/persona_chat_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/domain/models/character_message.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/ui/horizonte/view_models/inbox_viewmodel.dart';
import 'package:memex/utils/result.dart';

class _Router extends Fake implements MemexRouter {
  @override
  Future<Result<List<PersonaUnreadThread>>> fetchUnreadPersonaThreads() async =>
      Ok([PersonaUnreadThread(character: _character('a'), unreadCount: 2)]);
}

class _Characters extends Fake implements CharacterService {
  @override
  Future<List<CharacterModel>> getAllCharacters(String userId) async =>
      [_character('a'), _character('b'), _character('c')];
}

class _Chats extends Fake implements PersonaChatService {
  @override
  Future<int> getUnreadCount(String characterId, {String? userId}) async =>
      const {'a': 1, 'b': 0, 'c': 3}[characterId]!;

  @override
  Future<PersonaChatMessage?> getLastMessage(
    String characterId, {
    String? userId,
  }) async =>
      PersonaChatMessage(
        id: 1,
        characterId: characterId,
        isFromCharacter: true,
        content: 'Oi de $characterId',
        isRead: false,
        timestamp: DateTime.utc(2026, 5, characterId == 'c' ? 12 : 11),
        messageType: characterId == 'a'
            ? PersonaChatMessageTypes.emoji
            : PersonaChatMessageTypes.text,
        origin: '',
      );
}

CharacterModel _character(String id) => CharacterModel(
      id: id,
      name: 'Persona $id',
      tags: const [],
      persona: '',
      enabled: true,
    );

void main() {
  group('InboxViewModel', () {
    late _Router router;
    late List<CardAttachmentData> pending;
    late bool fails;

    setUp(() {
      EventBusService.instance.connect();
      router = _Router();
      fails = false;
      pending = const [
        CardAttachmentData(id: 'q1', type: 'clarification_request', data: {}),
      ];
    });

    InboxViewModel create() => InboxViewModel(
          router: router,
          loadPending: () async =>
              fails ? throw StateError('database') : pending,
        );

    test('loads what is waiting and follows the changes', () async {
      final viewModel = create();
      addTearDown(viewModel.dispose);
      await viewModel.ensureLoaded();
      expect(viewModel.pending.single.id, 'q1');
      expect(viewModel.personas.single.character.id, 'a');

      pending = const [];
      EventBusService.instance.emitEvent(AttachmentsChangedMessage());
      await pumpEventQueue();
      expect(viewModel.pending, isEmpty);
      expect(viewModel.personas, hasLength(1));
    });

    test('a failure keeps what was already there', () async {
      final viewModel = create();
      addTearDown(viewModel.dispose);
      await viewModel.ensureLoaded();
      fails = true;
      await viewModel.refresh();
      expect(viewModel.hasError, isTrue);
      expect(viewModel.pending, hasLength(1));
    });
  });

  test('unread personas come with the last message, newest first', () async {
    final threads = await PersonaChatRepository(
      characterService: _Characters(),
      chatService: _Chats(),
    ).loadUnreadThreads('u');

    expect(threads.map((thread) => thread.character.id), ['c', 'a']);
    expect(threads.first.lastMessage, 'Oi de c');
    // An emoji code is not something to read in the list.
    expect(threads.last.lastMessage, isNull);
  });
}
