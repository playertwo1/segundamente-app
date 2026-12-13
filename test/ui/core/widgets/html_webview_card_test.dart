import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HtmlWebViewCard.buildTimelineHtmlDocument', () {
    tearDown(() {
      UserStorage.localeNotifier.value = const Locale('en');
    });

    test('sets html lang attribute from UserStorage.localeNotifier in pt',
        () async {
      SharedPreferences.setMockInitialValues({'language': 'pt'});
      await UserStorage.initL10n();

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        getProcessingCardHtml('Nota teste'),
      );

      expect(doc, contains('<html lang="pt">'));
      expect(doc, contains('<title>Segunda Mente</title>'));
      expect(doc, isNot(contains('user-scalable=no')));
      expect(doc, isNot(contains('maximum-scale=1.0')));
      expect(doc, contains('Processando...'));
    });

    test('sets data-interactive="true" when interactive is true', () async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await UserStorage.initL10n();

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        getProcessingCardHtml('Note'),
        interactive: true,
      );

      expect(doc, contains('<html lang="en" data-interactive="true">'));
    });

    test('injects lang on full HTML documents missing lang attribute', () {
      UserStorage.localeNotifier.value = const Locale('pt');

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<!DOCTYPE html><html><head><title>T</title></head><body><p>Hi</p></body></html>',
      );

      expect(doc, contains('<html lang="pt">'));
    });

    test('preserves existing lang attribute on full HTML documents', () {
      UserStorage.localeNotifier.value = const Locale('pt');

      final doc = HtmlWebViewCard.buildTimelineHtmlDocument(
        '<!DOCTYPE html><html lang="en"><head><title>T</title></head><body><p>Hi</p></body></html>',
      );

      expect(doc, contains('<html lang="en">'));
      expect(doc, isNot(contains('lang="pt"')));
    });
  });
}
