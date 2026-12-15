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

  test('renders accessible OAuth missing-code HTML in English', () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthMissingCodePage();

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(
      html,
      contains('<meta name="viewport" content="width=device-width, initial-scale=1" />'),
    );
    expect(html, contains('<title>Authorization incomplete</title>'));
    expect(html, contains('<main class="card">'));
    expect(html, contains('<div class="icon" aria-hidden="true">⚠️</div>'));
    expect(html, contains('<h1>Authorization incomplete</h1>'));
    expect(
      html,
      contains(
        '<p>No authorization code was received. Please return to Segunda Mente and try again.</p>',
      ),
    );
    expect(
      html,
      contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'),
    );
    expect(html, contains('.btn:focus-visible'));
    expect(html, contains('@media (prefers-color-scheme: dark)'));
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('setTimeout')));
    expect(html, isNot(contains('window.close')));
  });

  test('renders localized OAuth missing-code HTML in Portuguese', () async {
    await UserStorage.setLocale(const Locale('pt'));

    final html = oauthMissingCodePage();

    expect(html, contains('<html lang="pt">'));
    expect(html, contains('<title>Autorização incompleta</title>'));
    expect(html, contains('<h1>Autorização incompleta</h1>'));
    expect(
      html,
      contains(
        '<p>Nenhum código de autorização foi recebido. Volte à Segunda Mente e tente novamente.</p>',
      ),
    );
    expect(
      html,
      contains('<a class="btn" href="memex://">Voltar à Segunda Mente</a>'),
    );
  });

  test('renders accessible OAuth error HTML in English and Portuguese',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final enHtml = oauthErrorPage();
    expect(enHtml, startsWith('<!DOCTYPE html>'));
    expect(enHtml, contains('<html lang="en">'));
    expect(enHtml, contains('<title>Authorization failed</title>'));
    expect(enHtml, contains('<main class="card">'));
    expect(enHtml, contains('<h1>Authorization failed</h1>'));
    expect(
      enHtml,
      contains(
        '<p>Authorization could not be completed. You can close this browser and return to Segunda Mente.</p>',
      ),
    );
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
    expect(ptHtml, contains('<h1>Autorização cancelada</h1>'));
    expect(
      ptHtml,
      contains(
        '<p>O login foi cancelado. Você já pode fechar este navegador e voltar à Segunda Mente.</p>',
      ),
    );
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
        '<p>Authorization failed: &lt;script&gt;alert(&quot;xss&quot;)&lt;&#47;script&gt; &amp; access_denied</p>',
      ),
    );
  });
}
