import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/google_agenda_service.dart';
import 'package:memex/domain/models/google_agenda.dart';

void main() {
  test('parse keeps the wall clock, drops cancelled and follows the page token',
      () {
    final page = parseGoogleAgendaPage({
      'nextPageToken': 'next',
      'items': [
        {
          'id': 'all-day',
          'summary': 'Folga',
          'start': {'date': '2026-11-28'},
          'status': 'confirmed',
        },
        {
          'id': 'instance-1',
          'summary': 'Reunião',
          'start': {
            'dateTime': '2026-11-28T15:30:00-03:00',
            'timeZone': 'America/Sao_Paulo',
          },
        },
        {
          'id': 'gone',
          'summary': 'Cancelado',
          'status': 'cancelled',
          'start': {'dateTime': '2026-11-28T16:00:00-03:00'},
        },
      ],
    });

    expect(page.nextPageToken, 'next');
    expect(page.events.map((event) => event.id), ['all-day', 'instance-1']);
    expect(page.events.first.allDay, isTrue);
    expect(page.events.first.start, '2026-11-28');
    expect(googleAgendaWhen(page.events[1]), '15:30 America/Sao_Paulo');
  });

  test('auth classification never echoes the token text', () {
    const token = 'ya29.secret-token';
    final kind = classifyGoogleAgendaAuthError(
      Exception('ApiException: 10 DEVELOPER_ERROR $token'),
    );
    final failure = GoogleAgendaFailure(kind);
    expect(kind, GoogleAgendaFailureKind.notConfigured);
    expect(failure.toString().contains(token), isFalse);
  });

  test('read states stay separate from a failed local calendar', () async {
    final http = _FakeHttp();
    final auth = _FakeAuth();
    final service = GoogleAgendaService(auth: auth, http: http);
    final day = DateTime(2026, 11, 28);

    auth.session = null;
    expect(
      (await service.snapshotForDay(day)).link,
      GoogleAgendaLink.notConnected,
    );

    auth.session = const GoogleAgendaSession(
      email: 'ada@example.com',
      accessToken: 'token-a',
    );
    http.pages = [
      _page([
        {
          'id': 'e1',
          'summary': 'Consulta',
          'start': {'dateTime': '2026-11-28T09:00:00-03:00'},
        },
      ]),
    ];
    final ready = await service.snapshotForDay(day);
    expect(ready.link, GoogleAgendaLink.ready);
    expect(ready.accountEmail, 'ada@example.com');
    expect(ready.events.single.title, 'Consulta');

    http.fail = true;
    final offline = await service.snapshotForDay(day);
    expect(offline.link, GoogleAgendaLink.offline);
    expect(offline.stale, isTrue);
    expect(offline.events.single.id, 'e1');

    auth.session = const GoogleAgendaSession(
      email: 'other@example.com',
      accessToken: 'token-b',
    );
    final other = await service.snapshotForDay(day);
    expect(other.link, GoogleAgendaLink.offline);
    expect(other.stale, isFalse);
    expect(other.events, isEmpty);
    expect(other.accountEmail, isNull);

    http.fail = false;
    http.status = 401;
    auth.session = const GoogleAgendaSession(
      email: 'ada@example.com',
      accessToken: 'token-a',
    );
    final revoked = await service.snapshotForDay(day);
    expect(revoked.link, GoogleAgendaLink.reconnect);
    expect(revoked.events, isEmpty);

    http.status = 200;
    http.pages = [_page(const [])];
    final empty = await service.connectForDay(day);
    expect(empty.link, GoogleAgendaLink.empty);

    var disconnected = false;
    auth.onDisconnect = () => disconnected = true;
    await service.disconnect();
    expect(disconnected, isTrue);
    expect(
      (await service.snapshotForDay(day)).link,
      GoogleAgendaLink.notConnected,
    );
  });

  test('stops after eight pages', () async {
    final http = _FakeHttp()..repeatPage = true;
    final service = GoogleAgendaService(
      auth: _FakeAuth()
        ..session = const GoogleAgendaSession(
          email: 'ada@example.com',
          accessToken: 'token-a',
        ),
      http: http,
    );

    final snapshot = await service.snapshotForDay(DateTime(2026, 11, 28));
    expect(http.calls, 8);
    expect(snapshot.events, hasLength(8));
  });
}

String _page(List<Map<String, Object?>> items, {String? token}) => jsonEncode({
      'items': items,
      if (token != null) 'nextPageToken': token,
    });

class _FakeAuth implements GoogleAgendaAuth {
  GoogleAgendaSession? session;
  void Function()? onDisconnect;

  @override
  Future<GoogleAgendaSession?> connect() async => session;

  @override
  Future<GoogleAgendaSession?> current() async => session;

  @override
  Future<void> disconnect() async {
    session = null;
    onDisconnect?.call();
  }
}

class _FakeHttp implements GoogleAgendaHttp {
  List<String> pages = const [];
  var cursor = 0;
  var calls = 0;
  var status = 200;
  var fail = false;
  var repeatPage = false;

  @override
  Future<GoogleAgendaHttpResult> get(
    Uri uri, {
    required String accessToken,
  }) async {
    calls++;
    expect(uri.host, 'www.googleapis.com');
    expect(accessToken.startsWith('token-'), isTrue);
    if (fail) {
      throw const GoogleAgendaFailure(GoogleAgendaFailureKind.offline);
    }
    if (repeatPage) {
      return GoogleAgendaHttpResult(
        status: status,
        body:
            '{"items":[{"id":"p$calls","summary":"P$calls","start":{"dateTime":"2026-11-28T10:00:00-03:00"}}],"nextPageToken":"more"}',
      );
    }
    final body = cursor < pages.length ? pages[cursor] : '{"items":[]}';
    cursor++;
    return GoogleAgendaHttpResult(status: status, body: body);
  }
}
