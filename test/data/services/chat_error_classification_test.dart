import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/chat_service.dart';
import 'package:memex/domain/models/task_exceptions.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  group('buildChatErrorEvent', () {
    test('classifies SocketException as retryable networkError in Portuguese',
        () {
      const rawError = SocketException('Connection reset by peer');
      final event = buildChatErrorEvent('turn-net', rawError);

      expect(event.turnId, 'turn-net');
      expect(event.category, LlmErrorCategory.networkError);
      expect(event.retryable, isTrue);
      expect(event.userMessage, UserStorage.l10n.llmNetworkError);
      expect(event.error, event.userMessage);
      expect(event.technicalDetail, contains('SocketException'));
    });

    test('classifies TimeoutException as retryable networkError', () {
      final rawError = TimeoutException('Request timed out');
      final event = buildChatErrorEvent('turn-timeout', rawError);

      expect(event.category, LlmErrorCategory.networkError);
      expect(event.retryable, isTrue);
      expect(event.userMessage, UserStorage.l10n.llmNetworkError);
      expect(event.technicalDetail, contains('TimeoutException'));
    });

    test('classifies HTTP 500 as serverError without raw JSON in userMessage',
        () {
      final rawError = Exception(
        'Failed to generate from OpenAI: 500 Internal Server Error '
        '{error: {message: upstream gateway crashed, type: server_error}}',
      );
      final event = buildChatErrorEvent('turn-500', rawError);

      expect(event.category, LlmErrorCategory.serverError);
      expect(event.retryable, isTrue);
      expect(event.userMessage, UserStorage.l10n.llmServerError);
      expect(event.userMessage, isNot(contains('upstream gateway crashed')));
      expect(event.technicalDetail, contains('500 Internal Server Error'));
    });

    test('classifies HTTP 401 and 403 as non-retryable authenticationError',
        () {
      for (final code in ['401 Unauthorized', '403 Forbidden']) {
        final rawError = Exception(
          'Provider rejected request: $code '
          '{error: {message: invalid api key, type: auth_error}}',
        );
        final event = buildChatErrorEvent('turn-auth', rawError);

        expect(event.category, LlmErrorCategory.authenticationError);
        expect(event.retryable, isFalse);
        expect(event.userMessage, UserStorage.l10n.llmAuthError);
        expect(event.userMessage, isNot(contains('invalid api key')));
        expect(event.technicalDetail, contains(code));
      }
    });

    test('classifies InvalidModelConfigException as authenticationError', () {
      final rawError = InvalidModelConfigException('LLM API Key is empty');
      final event = buildChatErrorEvent('turn-config', rawError);

      expect(event.category, LlmErrorCategory.authenticationError);
      expect(event.retryable, isFalse);
      expect(event.userMessage, UserStorage.l10n.llmAuthError);
      expect(event.technicalDetail, contains('LLM API Key is empty'));
    });

    test('classifies HTTP 429 as retryable rateLimit and 400 as non-retryable',
        () {
      final rateLimitEvent =
          buildChatErrorEvent('turn-429', Exception('HTTP 429 Too Many'));
      expect(rateLimitEvent.category, LlmErrorCategory.rateLimit);
      expect(rateLimitEvent.retryable, isTrue);
      expect(rateLimitEvent.userMessage, contains(UserStorage.l10n.llmRateLimitError));

      final badReqEvent =
          buildChatErrorEvent('turn-400', Exception('HTTP 400 Bad Request'));
      expect(badReqEvent.category, LlmErrorCategory.badRequest);
      expect(badReqEvent.retryable, isFalse);
      expect(badReqEvent.userMessage, contains(UserStorage.l10n.llmBadRequestError));
    });
  });

  group('ChatService.sendMessage turnId propagation', () {
    test('preserves caller turnId on unlogged-in structured ChatErrorEvent',
        () async {
      final events = await ChatService.instance
          .sendMessage('Olá', turnId: 'client-turn-42')
          .toList();

      expect(events, hasLength(1));
      final errorEvent = events.single as ChatErrorEvent;
      expect(errorEvent.turnId, 'client-turn-42');
      expect(errorEvent.retryable, isFalse);
      expect(errorEvent.userMessage, UserStorage.l10n.userIdNotFound);
    });
  });
}
