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

  test(
      'OAuth missing-code page renders localized AMOLED HTML document in English',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthMissingCodePage();

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(html, contains('data-status="missingCode"'));
    expect(html, contains('role="alert"'));
    expect(html, contains('Authorization code missing'));
    expect(html, contains('color-scheme: dark;'));
    expect(html, contains('--sm-bg: #000000;'));
    expect(html, contains('min-height: 48px;'));
    expect(html,
        contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'));
    expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
    expect(html.toLowerCase(), isNot(contains('box-shadow')));
  });

  test(
      'OAuth missing-code page renders localized AMOLED HTML document in Portuguese',
      () async {
    await UserStorage.setLocale(const Locale('pt'));

    final html = oauthMissingCodePage();

    expect(html, contains('<html lang="pt">'));
    expect(html, contains('Código de autorização ausente'));
    expect(html,
        contains('<a class="btn" href="memex://">Voltar à Segunda Mente</a>'));
  });

  test('OAuth error page renders localized AMOLED HTML and escapes XSS detail',
      () async {
    await UserStorage.setLocale(const Locale('en'));

    final html = oauthErrorPage(
      detail: '<script>alert("xss")</script> & access_denied',
    );

    expect(html, startsWith('<!DOCTYPE html>'));
    expect(html, contains('<html lang="en">'));
    expect(html, contains('data-status="error"'));
    expect(html, contains('role="alert"'));
    expect(html, contains('Authorization failed'));
    expect(html, isNot(contains('<script>')));
    expect(
      html,
      contains(
        '<p class="detail">&lt;script&gt;alert(&quot;xss&quot;)&lt;&#47;script&gt; &amp; access_denied</p>',
      ),
    );
    expect(html,
        contains('<a class="btn" href="memex://">Return to Segunda Mente</a>'));
    expect(html.toUpperCase(), isNot(contains('#FFFFFF')));
    expect(html.toLowerCase(), isNot(contains('box-shadow')));
  });
}
