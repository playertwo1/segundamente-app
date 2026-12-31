import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/card_attachment_service.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/persona_chat.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/utils/result.dart';

/// What waits for the person in the "Caixa" tab: questions and proposals of
/// the AI, and unread messages of the personas.
class InboxViewModel extends ChangeNotifier {
  InboxViewModel({
    required MemexRouter router,
    Future<List<CardAttachmentData>> Function()? loadPending,
    EventBusService? eventBus,
  })  : _router = router,
        _loadPending =
            loadPending ?? CardAttachmentService.instance.getPendingAttachments,
        _eventBus = eventBus ?? EventBusService.instance;

  static const _events = [
    EventBusMessageType.attachmentsChanged,
    EventBusMessageType.cardUpdated,
    EventBusMessageType.characterUpdated,
    EventBusMessageType.personaChatMessageAdded,
    EventBusMessageType.personaChatUnreadChanged,
  ];

  final MemexRouter _router;
  final Future<List<CardAttachmentData>> Function() _loadPending;
  final EventBusService _eventBus;

  List<CardAttachmentData> pending = const [];
  List<PersonaUnreadThread> personas = const [];

  /// True when the last load failed; what was already loaded stays.
  bool hasError = false;
  bool _initialized = false;
  bool _disposed = false;
  int _generation = 0;

  Future<void> ensureLoaded() async {
    if (_initialized || _disposed) return;
    _initialized = true;
    for (final event in _events) {
      _eventBus.addHandler(event, _onEvent);
    }
    await refresh();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final personasResult = await _router.fetchUnreadPersonaThreads();
    final pendingResult = await runResult(_loadPending);
    if (_disposed || generation != _generation) return;
    hasError = personasResult.isError || pendingResult.isError;
    personasResult.when(onOk: (value) => personas = value, onError: (_, __) {});
    pendingResult.when(onOk: (value) => pending = value, onError: (_, __) {});
    notifyListeners();
  }

  void _onEvent(EventBusMessage _) => unawaited(refresh());

  @override
  void dispose() {
    _disposed = true;
    if (_initialized) {
      for (final event in _events) {
        _eventBus.removeHandler(event, _onEvent);
      }
    }
    super.dispose();
  }
}
