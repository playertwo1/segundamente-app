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

  test('renders accessible OAuth success HTML in English', () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthSuccessPage();

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(html, contains('<title>Authorization successful</title>'));
    expect(html, contains('<main class="card">'));
    expect(html, contains('<div class="icon" aria-hidden="true">✅</div>'));
    expect(html, contains('<h1>Authorization successful</h1>'));
    expect(
      html,
      contains(
        '<p>You can now close this browser and return to Segunda Mente.</p>',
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

  test('renders localized OAuth success HTML in Portuguese', () async {
    await UserStorage.setLocale(const Locale('pt'));

    final html = oauthSuccessPage();

    expect(html, contains('<html lang="pt">'));
    expect(html, contains('<title>Autorização concluída</title>'));
    expect(html, contains('<h1>Autorização concluída</h1>'));
    expect(
      html,
      contains(
        '<p>Você já pode fechar este navegador e voltar à Segunda Mente.</p>',
      ),
    );
    expect(
      html,
      contains('<a class="btn" href="memex://">Voltar à Segunda Mente</a>'),
    );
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

  test('escapes interpolated HTML special characters', () {
    final html = oauthSuccessPage(
      title: 'Auth <Done> & "Ready"',
      message: "Close <script>alert('xss')</script> & return",
      returnToAppLabel: 'Back -> "App" & Home',
    );

    expect(html, isNot(contains('<Done>')));
    expect(html, isNot(contains('<script>')));
    expect(
      html,
      contains('<title>Auth &lt;Done&gt; &amp; &quot;Ready&quot;</title>'),
    );
    expect(
      html,
      contains('<h1>Auth &lt;Done&gt; &amp; &quot;Ready&quot;</h1>'),
    );
    expect(
      html,
      contains(
        '<p>Close &lt;script&gt;alert(&#39;xss&#39;)&lt;&#47;script&gt; &amp; return</p>',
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
