import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/local_server_service.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  test('OAuth missing-code page renders localized AMOLED HTML document in English',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthMissingCodePage();

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(
      html,
      contains('<meta name="viewport" content="width=device-width, initial-scale=1" />'),
    );
    expect(html, contains('data-status="missingCode"'));
    expect(html, contains('role="alert"'));
    expect(html, contains('<title>Authorization code missing</title>'));
    expect(html, contains('Authorization code missing'));
    expect(html, contains('color-scheme: dark;'));
    expect(html, contains('--sm-bg: #000000;'));
    expect(html, contains('min-height: 48px;'));
    expect(html, contains('.btn:focus-visible'));
    expect(html, contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'));
    expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
    expect(html.toLowerCase(), isNot(contains('box-shadow')));
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('setTimeout')));
    expect(html, isNot(contains('window.close')));
  });

  test('OAuth missing-code page renders localized AMOLED HTML document in Portuguese',
      () async {
    await UserStorage.setLocale(const Locale('pt'));

    final html = oauthMissingCodePage();

    expect(html, contains('<html lang="pt">'));
    expect(html, contains('<title>Código de autorização ausente</title>'));
    expect(html, contains('Código de autorização ausente'));
    expect(html, contains('<a class="btn" href="memex://">Voltar à Segunda Mente</a>'));
  });

  test('renders accessible AMOLED OAuth error HTML in English and Portuguese',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final enHtml = oauthErrorPage();
    expect(enHtml, startsWith('<!DOCTYPE html>'));
    expect(enHtml, contains('<html lang="en">'));
    expect(enHtml, contains('data-status="error"'));
    expect(enHtml, contains('role="alert"'));
    expect(enHtml, contains('<title>Authorization failed</title>'));
    expect(
      enHtml,
      contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'),
    );
    expect(enHtml, isNot(contains('<script')));

    await UserStorage.setLocale(const Locale('pt'));
    final ptHtml = oauthErrorPage(
      title: UserStorage.l10n.oauthCancelledTitle,
      message: UserStorage.l10n.oauthCancelledMessage,
      locale: const Locale('pt', 'BR'),
    );
    expect(ptHtml, contains('<html lang="pt-BR">'));
    expect(ptHtml, contains('<title>Autorização cancelada</title>'));
    expect(ptHtml, contains('Autorização cancelada'));
  });

  test('escapes dynamic error query parameter details in oauthErrorPage',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthErrorPage(
      detail: '<script>alert("xss")</script> & access_denied',
    );

    expect(html, isNot(contains('<script>')));
    expect(
      html,
      contains(
        '<p class="detail">&lt;script&gt;alert(&quot;xss&quot;)&lt;&#47;script&gt; &amp; access_denied</p>',
      ),
    );
  });
}
