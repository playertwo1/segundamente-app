// Copyright 2024 The Memex team. All rights reserved.
// Aligned with Compass: route path constants for go_router.

import 'package:memex/domain/models/floating_chat_mode.dart';

/// Route path constants for [GoRouter].
/// ViewModels are created in route builders and passed to screens.
abstract final class AppRoutes {
  AppRoutes._();

  /// Home (main screen with tabs).
  static const String home = '/';

  /// Floating chat sheet over the home screen (F15-02); the mode is a query.
  static const String floatingChat = '/floating-chat';

  /// Location of the floating chat sheet in [mode]; `/floating-chat?mode=talk`.
  static String floatingChatFor(FloatingChatMode mode) =>
      '$floatingChat?mode=${mode.wireName}';

  /// Compact capture sheet over the home screen (F15-04); the mode is a query.
  static const String floatingCapture = '/floating-capture';

  /// Todo editor over the home screen (F15-05, "+ tarefa").
  static const String floatingTodoAdd = '/floating-todo-add';

  /// Completes one Todo task with no UI (F15-05); the task id is a query.
  static const String floatingTodoComplete = '/floating-todo-complete';

  static String floatingTodoCompleteFor(String todoId) =>
      '$floatingTodoComplete?id=${Uri.encodeQueryComponent(todoId)}';

  /// Location of whichever floating sheet [mode] belongs to.
  static String floatingLocationFor(FloatingChatMode mode) => switch (mode) {
        FloatingChatMode.todoAdd => floatingTodoAdd,
        FloatingChatMode.todoComplete => floatingTodoComplete,
        _ => mode.isCapture
            ? '$floatingCapture?mode=${mode.wireName}'
            : floatingChatFor(mode),
      };

  /// Location for a launch from the Android side; a Todo completion carries its id.
  static String floatingLocationForLaunch(FloatingLaunch launch) =>
      launch.todoId == null
          ? floatingLocationFor(launch.mode)
          : floatingTodoCompleteFor(launch.todoId!);

  /// User setup (onboarding).
  static const String userSetup = '/user-setup';

  /// Personal center (settings).
  static const String personalCenter = '/personal-center';

  /// Journaling stats.
  static const String journalingStats = '/journaling-stats';

  /// Timeline card detail; push with [timelineCardDetailFor].
  static const String timelineCardDetail = '/card';

  /// Record ids look like `2026/12/24.md#ts_1`, so they must be encoded to fit
  /// in one path segment.
  static String timelineCardDetailFor(String cardId) =>
      '$timelineCardDetail/${Uri.encodeComponent(cardId)}';

  static const String _cardLinkPrefix = 'memex://card/';

  /// The record id in a `memex://card/<id>` chat link, encoded or not.
  static String? cardIdFromLink(String href) {
    if (!href.startsWith(_cardLinkPrefix)) return null;
    final raw = href.substring(_cardLinkPrefix.length);
    if (raw.isEmpty) return null;
    try {
      return Uri.decodeComponent(raw);
    } on ArgumentError {
      return raw;
    }
  }

  /// Calendar (push with extra: DateTime initialDate).
  static const String calendar = '/calendar';

  /// Interactive journal map of geotagged entries.
  static const String journalMap = '/map';

  /// Chat history (push with extra: Map with agentName, title).
  static const String chatHistory = '/chat-history';

  /// Memory.
  static const String memory = '/memory';
  static const String todo = '/todo';
  static const String mediaLibrary = '/media-library';
  static const String lumenNotes = '/lumen-notes';

  /// Document made from a comment thread; push as '/document/$id'.
  static const String threadDocument = '/document';
  static const String tags = '/tags';
  static const String topics = '/topics';
  static const String savedViews = '/views';
  static const String glossary = '/glossary';

  /// Global search (reference 16).
  static const String search = '/search';

  /// Background task activity (reference 18).
  static const String activity = '/activity';

  /// Character config.
  static const String characterConfig = '/character-config';

  /// Character editor (extra: optional CharacterModel).
  static const String characterEdit = '/character-edit';

  /// Persona chat; push as '/persona-chat/$characterId'.
  static const String personaChat = '/persona-chat';

  /// Tavern character card import.
  static const String tavernImport = '/tavern-import';
}
