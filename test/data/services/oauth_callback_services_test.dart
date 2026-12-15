import 'dart:async';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/claude_auth_service.dart';
import 'package:memex/data/services/gemini_auth_service.dart';
import 'package:memex/data/services/openai_auth_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _expectAmoledOAuthDocument(
  String? html, {
  required String expectedStatus,
}) {
  expect(html, isNotNull);
  final doc = html!;
  expect(doc, startsWith('<!DOCTYPE html>'));
  expect(doc, contains('color-scheme: dark;'));
  expect(doc, contains('--sm-bg: #000000;'));
  expect(doc, contains('--sm-text-primary: #F3EEE6;'));
  expect(doc, contains('--sm-accent: #E99A3D;'));
  expect(doc, contains('min-height: 48px;'));
  expect(doc, contains('href="memex://"'));
  expect(doc, contains('data-status="$expectedStatus"'));
  expect(doc.toUpperCase(), isNot(contains('#FFFFFF')));
  expect(doc.toLowerCase(), isNot(contains('box-shadow')));
  expect(doc.toLowerCase(), isNot(contains('linear-gradient')));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.setLocale(const Locale('pt'));
  });

  group('OpenAiAuthService.handleOAuthCallback', () {
    test('returns AMOLED pages for all callback states and escapes XSS errors',
        () async {
      final cancelCompleter = Completer<Map<String, String>?>();
      final cancelHtml = OpenAiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/cancel'),
        expectedState: 'st1',
        completer: cancelCompleter,
      );
      _expectAmoledOAuthDocument(cancelHtml, expectedStatus: 'cancelled');
      expect(await cancelCompleter.future, isNull);

      final badStateCompleter = Completer<Map<String, String>?>();
      final badStateFuture = expectLater(
        badStateCompleter.future,
        throwsA(anything),
      );
      final badStateHtml = OpenAiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/auth/callback?state=wrong'),
        expectedState: 'st1',
        completer: badStateCompleter,
      );
      _expectAmoledOAuthDocument(badStateHtml, expectedStatus: 'invalidState');
      await badStateFuture;

      final errorCompleter = Completer<Map<String, String>?>();
      final errorFuture = expectLater(errorCompleter.future, throwsA(anything));
      final errorHtml = OpenAiAuthService.handleOAuthCallback(
        uri: Uri.parse(
          'http://localhost:1455/auth/callback?state=st1&error=%3Cscript%3Ealert(1)%3C/script%3E',
        ),
        expectedState: 'st1',
        completer: errorCompleter,
      );
      _expectAmoledOAuthDocument(errorHtml, expectedStatus: 'error');
      expect(errorHtml, isNot(contains('<script>')));
      expect(
        errorHtml,
        contains('&lt;script&gt;alert(1)&lt;&#47;script&gt;'),
      );
      await errorFuture;

      final missingCodeCompleter = Completer<Map<String, String>?>();
      final missingCodeFuture = expectLater(
        missingCodeCompleter.future,
        throwsA(anything),
      );
      final missingCodeHtml = OpenAiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/auth/callback?state=st1'),
        expectedState: 'st1',
        completer: missingCodeCompleter,
      );
      _expectAmoledOAuthDocument(missingCodeHtml,
          expectedStatus: 'missingCode');
      await missingCodeFuture;

      final successCompleter = Completer<Map<String, String>?>();
      final successHtml = OpenAiAuthService.handleOAuthCallback(
        uri:
            Uri.parse('http://localhost:1455/auth/callback?state=st1&code=abc'),
        expectedState: 'st1',
        completer: successCompleter,
      );
      _expectAmoledOAuthDocument(successHtml, expectedStatus: 'success');
      expect(await successCompleter.future, {'code': 'abc'});
    });
  });

  group('ClaudeAuthService.handleOAuthCallback', () {
    test('returns AMOLED pages for all callback states and escapes XSS errors',
        () async {
      final cancelCompleter = Completer<Map<String, String>?>();
      final cancelHtml = ClaudeAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/cancel'),
        expectedState: 'st2',
        completer: cancelCompleter,
      );
      _expectAmoledOAuthDocument(cancelHtml, expectedStatus: 'cancelled');
      expect(await cancelCompleter.future, isNull);

      final badStateCompleter = Completer<Map<String, String>?>();
      final badStateFuture = expectLater(
        badStateCompleter.future,
        throwsA(anything),
      );
      final badStateHtml = ClaudeAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/callback?state=wrong&code=123'),
        expectedState: 'st2',
        completer: badStateCompleter,
      );
      _expectAmoledOAuthDocument(badStateHtml, expectedStatus: 'invalidState');
      await badStateFuture;

      final errorCompleter = Completer<Map<String, String>?>();
      final errorFuture = expectLater(errorCompleter.future, throwsA(anything));
      final errorHtml = ClaudeAuthService.handleOAuthCallback(
        uri: Uri.parse(
          'http://localhost:1455/callback?error=access_denied&error_description=%3Cimg%20src=x%20onerror=alert(1)%3E',
        ),
        expectedState: 'st2',
        completer: errorCompleter,
      );
      _expectAmoledOAuthDocument(errorHtml, expectedStatus: 'error');
      expect(errorHtml, isNot(contains('<img src=x')));
      expect(
        errorHtml,
        contains('&lt;img src=x onerror=alert(1)&gt;'),
      );
      await errorFuture;

      final missingCodeCompleter = Completer<Map<String, String>?>();
      final missingCodeFuture = expectLater(
        missingCodeCompleter.future,
        throwsA(anything),
      );
      final missingCodeHtml = ClaudeAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/callback?state=st2'),
        expectedState: 'st2',
        completer: missingCodeCompleter,
      );
      _expectAmoledOAuthDocument(missingCodeHtml,
          expectedStatus: 'missingCode');
      await missingCodeFuture;

      final successCompleter = Completer<Map<String, String>?>();
      final successHtml = ClaudeAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:1455/callback?state=st2&code=xyz'),
        expectedState: 'st2',
        completer: successCompleter,
      );
      _expectAmoledOAuthDocument(successHtml, expectedStatus: 'success');
      expect(await successCompleter.future, {'code': 'xyz'});
    });
  });

  group('GeminiAuthService.handleOAuthCallback', () {
    test('returns AMOLED pages for all callback states and escapes XSS errors',
        () async {
      final cancelCompleter = Completer<Map<String, String>?>();
      final cancelHtml = GeminiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:8085/cancel'),
        expectedState: 'st3',
        completer: cancelCompleter,
      );
      _expectAmoledOAuthDocument(cancelHtml, expectedStatus: 'cancelled');
      expect(await cancelCompleter.future, isNull);

      final badStateCompleter = Completer<Map<String, String>?>();
      final badStateFuture = expectLater(
        badStateCompleter.future,
        throwsA(anything),
      );
      final badStateHtml = GeminiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:8085/oauth2callback?state=wrong'),
        expectedState: 'st3',
        completer: badStateCompleter,
      );
      _expectAmoledOAuthDocument(badStateHtml, expectedStatus: 'invalidState');
      await badStateFuture;

      final errorCompleter = Completer<Map<String, String>?>();
      final errorFuture = expectLater(errorCompleter.future, throwsA(anything));
      final errorHtml = GeminiAuthService.handleOAuthCallback(
        uri: Uri.parse(
          'http://localhost:8085/oauth2callback?error=%22%3E%3Csvg/onload=alert(1)%3E',
        ),
        expectedState: 'st3',
        completer: errorCompleter,
      );
      _expectAmoledOAuthDocument(errorHtml, expectedStatus: 'error');
      expect(errorHtml, isNot(contains('<svg/onload')));
      expect(
        errorHtml,
        contains('&quot;&gt;&lt;svg&#47;onload=alert(1)&gt;'),
      );
      await errorFuture;

      final missingCodeCompleter = Completer<Map<String, String>?>();
      final missingCodeFuture = expectLater(
        missingCodeCompleter.future,
        throwsA(anything),
      );
      final missingCodeHtml = GeminiAuthService.handleOAuthCallback(
        uri: Uri.parse('http://localhost:8085/oauth2callback?state=st3'),
        expectedState: 'st3',
        completer: missingCodeCompleter,
      );
      _expectAmoledOAuthDocument(missingCodeHtml,
          expectedStatus: 'missingCode');
      await missingCodeFuture;

      final successCompleter = Completer<Map<String, String>?>();
      final successHtml = GeminiAuthService.handleOAuthCallback(
        uri: Uri.parse(
          'http://localhost:8085/oauth2callback?state=st3&code=gem123',
        ),
        expectedState: 'st3',
        completer: successCompleter,
      );
      _expectAmoledOAuthDocument(successHtml, expectedStatus: 'success');
      expect(await successCompleter.future, {'code': 'gem123'});
    });
  });
}
