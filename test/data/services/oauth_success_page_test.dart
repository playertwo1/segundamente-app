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

  test('renders accessible AMOLED OAuth success HTML in English', () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthSuccessPage();

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(html, contains('<title>Authorization successful</title>'));
    expect(html, contains('<main class="card" data-status="success">'));
    expect(html, contains('<h1 role="status">Authorization successful</h1>'));
    expect(
      html,
      contains(
        '<p class="message">You can now close this browser and return to Segunda Mente.</p>',
      ),
    );
    expect(
      html,
      contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'),
    );
    expect(html, contains('color-scheme: dark;'));
    expect(html, contains('--sm-bg: #000000;'));
    expect(html, contains('--sm-text-primary: #F3EEE6;'));
    expect(html, contains('--sm-accent: #E99A3D;'));
    expect(html, contains('min-height: 48px;'));
    expect(html, contains('.btn:focus-visible'));
    expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
    expect(html.toUpperCase(), isNot(contains('#F8FAFC')));
    expect(html.toUpperCase(), isNot(contains('#1D4ED8')));
    expect(html.toUpperCase(), isNot(contains('#38BDF8')));
    expect(html.toLowerCase(), isNot(contains('box-shadow')));
    expect(html.toLowerCase(), isNot(contains('linear-gradient')));
    expect(html, isNot(contains('<script')));
    expect(html, isNot(contains('setTimeout')));
    expect(html, isNot(contains('window.close')));
  });

  test('renders localized AMOLED OAuth callback states in Portuguese',
      () async {
    await UserStorage.setLocale(const Locale('pt'));

    final successHtml = oauthSuccessPage();
    expect(successHtml, contains('<html lang="pt">'));
    expect(successHtml, contains('<title>Autorização concluída</title>'));
    expect(
        successHtml, contains('<h1 role="status">Autorização concluída</h1>'));
    expect(
      successHtml,
      contains(
        '<p class="message">Você já pode fechar este navegador e voltar à Segunda Mente.</p>',
      ),
    );
    expect(
      successHtml,
      contains('<a class="btn" href="memex://">Voltar à Segunda Mente</a>'),
    );

    final cancelledHtml = oauthCallbackPage(
      status: OAuthCallbackStatus.cancelled,
    );
    expect(cancelledHtml, contains('data-status="cancelled"'));
    expect(cancelledHtml, contains('Autorização cancelada'));
    expect(cancelledHtml, contains('href="memex://"'));
    expect(cancelledHtml, contains('min-height: 48px;'));

    final invalidStateHtml = oauthCallbackPage(
      status: OAuthCallbackStatus.invalidState,
    );
    expect(invalidStateHtml, contains('data-status="invalidState"'));
    expect(invalidStateHtml, contains('role="alert"'));
    expect(invalidStateHtml, contains('Estado de autorização inválido'));
    expect(invalidStateHtml, contains('href="memex://"'));

    final errorHtml = oauthCallbackPage(
      status: OAuthCallbackStatus.error,
      detail: 'access_denied',
    );
    expect(errorHtml, contains('data-status="error"'));
    expect(errorHtml, contains('role="alert"'));
    expect(errorHtml, contains('Falha na autorização'));
    expect(errorHtml, contains('<p class="detail">access_denied</p>'));
    expect(errorHtml, contains('href="memex://"'));
  });

  test('formats BCP 47 lang attribute with hyphens instead of underscores', () {
    final ptBrHtml = oauthSuccessPage(locale: const Locale('pt', 'BR'));
    expect(ptBrHtml, contains('<html lang="pt-BR">'));
    expect(ptBrHtml, isNot(contains('lang="pt_BR"')));

    final scriptHtml = oauthSuccessPage(
      locale: const Locale.fromSubtags(
        languageCode: 'pt',
        scriptCode: 'Latn',
        countryCode: 'BR',
      ),
    );
    expect(scriptHtml, contains('<html lang="pt-Latn-BR">'));
  });

  test('escapes interpolated HTML special characters including error detail',
      () {
    final html = oauthCallbackPage(
      status: OAuthCallbackStatus.error,
      title: 'Auth <Done> & "Ready"',
      message: "Close <script>alert('xss')</script> & return",
      detail: '<img src=x onerror="alert(1)"> & invalid',
      returnToAppLabel: 'Back -> "App" & Home',
    );

    expect(html, isNot(contains('<Done>')));
    expect(html, isNot(contains('<script>')));
    expect(html, isNot(contains('<img src=x')));
    expect(
      html,
      contains('<title>Auth &lt;Done&gt; &amp; &quot;Ready&quot;</title>'),
    );
    expect(
      html,
      contains(
          '<h1 role="alert">Auth &lt;Done&gt; &amp; &quot;Ready&quot;</h1>'),
    );
    expect(
      html,
      contains(
        '<p class="message">Close &lt;script&gt;alert(&#39;xss&#39;)&lt;&#47;script&gt; &amp; return</p>',
      ),
    );
    expect(
      html,
      contains(
        '<p class="detail">&lt;img src=x onerror=&quot;alert(1)&quot;&gt; &amp; invalid</p>',
      ),
    );
    expect(
      html,
      contains(
        '<a class="btn" href="memex://">Back -&gt; &quot;App&quot; &amp; Home</a>',
      ),
    );
  });
}
