import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:memex/domain/models/google_agenda.dart';
import 'package:memex/utils/logger.dart';

class GoogleAgendaSession {
  const GoogleAgendaSession({required this.email, required this.accessToken});

  final String email;

  /// Kept only for the request. Not stored, logged, or sent to the UI.
  final String accessToken;
}

abstract class GoogleAgendaAuth {
  Future<GoogleAgendaSession?> current();

  Future<GoogleAgendaSession?> connect();

  Future<void> disconnect();
}

class GoogleAgendaHttpResult {
  const GoogleAgendaHttpResult({required this.status, required this.body});

  final int status;
  final String body;
}

abstract class GoogleAgendaHttp {
  Future<GoogleAgendaHttpResult> get(
    Uri uri, {
    required String accessToken,
  });
}

class _AgendaCache {
  const _AgendaCache({required this.email, required this.events});

  final String email;
  final List<GoogleAgendaEvent> events;
}

/// Read-only Google Calendar source. Local cards stay on their own path.
///
/// Creating an event waits for a real read on the owner's phone (F13-04).
/// The Android client is matched by package and signing certificate; its id
/// is not embedded. Tokens stay with Play Services, not in SQLite or backup.
class GoogleAgendaService {
  GoogleAgendaService({
    required GoogleAgendaAuth auth,
    required GoogleAgendaHttp http,
  })  : _auth = auth,
        _http = http;

  static final GoogleAgendaService instance = GoogleAgendaService(
    auth: PlayServicesGoogleAgendaAuth(),
    http: HttpGoogleAgendaClient(),
  );

  static const _pageCap = 8; // shortcut: 8 pages of 50, raise if the primary calendar exceeds 400 events in the window
  static const _eventCap = 100;

  final GoogleAgendaAuth _auth;
  final GoogleAgendaHttp _http;
  final _logger = getLogger('GoogleAgendaService');
  _AgendaCache? _cache;

  Future<GoogleAgendaSnapshot> snapshotForDay(DateTime day) async {
    try {
      final session = await _auth.current();
      if (session == null) {
        _cache = null;
        return GoogleAgendaSnapshot.notConnected;
      }
      return await _load(session, day);
    } on GoogleAgendaFailure catch (failure) {
      return _fromFailure(failure);
    }
  }

  Future<GoogleAgendaSnapshot> connectForDay(DateTime day) async {
    try {
      final session = await _auth.connect();
      if (session == null) {
        _cache = null;
        return GoogleAgendaSnapshot.notConnected;
      }
      return await _load(session, day);
    } on GoogleAgendaFailure catch (failure) {
      return _fromFailure(failure);
    }
  }

  Future<void> disconnect() async {
    _cache = null;
    await _auth.disconnect();
  }

  Future<GoogleAgendaSnapshot> _load(
    GoogleAgendaSession session,
    DateTime day,
  ) async {
    if (_cache != null && _cache!.email != session.email) {
      _cache = null;
    }
    try {
      final events = await _fetch(session.accessToken, day);
      _cache = _AgendaCache(email: session.email, events: events);
      if (events.isEmpty) {
        return GoogleAgendaSnapshot(
          link: GoogleAgendaLink.empty,
          accountEmail: session.email,
        );
      }
      return GoogleAgendaSnapshot(
        link: GoogleAgendaLink.ready,
        accountEmail: session.email,
        events: events,
      );
    } on GoogleAgendaFailure catch (failure) {
      if (failure.kind == GoogleAgendaFailureKind.offline &&
          _cache != null &&
          _cache!.email == session.email) {
        return GoogleAgendaSnapshot(
          link: GoogleAgendaLink.offline,
          accountEmail: session.email,
          stale: true,
          events: _cache!.events,
        );
      }
      if (failure.kind == GoogleAgendaFailureKind.reconnect) {
        _cache = null;
        return GoogleAgendaSnapshot(
          link: GoogleAgendaLink.reconnect,
          accountEmail: session.email,
        );
      }
      return _fromFailure(failure);
    }
  }

  GoogleAgendaSnapshot _fromFailure(GoogleAgendaFailure failure) {
    switch (failure.kind) {
      case GoogleAgendaFailureKind.notConfigured:
        _cache = null;
        return const GoogleAgendaSnapshot(link: GoogleAgendaLink.notConfigured);
      case GoogleAgendaFailureKind.notConnected:
        _cache = null;
        return GoogleAgendaSnapshot.notConnected;
      case GoogleAgendaFailureKind.reconnect:
        _cache = null;
        return const GoogleAgendaSnapshot(link: GoogleAgendaLink.reconnect);
      case GoogleAgendaFailureKind.offline:
        final cache = _cache;
        if (cache == null) {
          return const GoogleAgendaSnapshot(link: GoogleAgendaLink.offline);
        }
        return GoogleAgendaSnapshot(
          link: GoogleAgendaLink.offline,
          accountEmail: cache.email,
          stale: true,
          events: cache.events,
        );
    }
  }

  Future<List<GoogleAgendaEvent>> _fetch(String accessToken, DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));
    final events = <GoogleAgendaEvent>[];
    String? pageToken;
    var pages = 0;
    while (pages < _pageCap && events.length < _eventCap) {
      pages++;
      final uri = Uri.https(
        'www.googleapis.com',
        '/calendar/v3/calendars/primary/events',
        {
          'singleEvents': 'true',
          'orderBy': 'startTime',
          'maxResults': '50',
          'timeMin': _rfc3339(start),
          'timeMax': _rfc3339(end),
          if (pageToken != null) 'pageToken': pageToken,
        },
      );
      final result = await _http.get(uri, accessToken: accessToken);
      if (result.status == 401 || result.status == 403) {
        throw const GoogleAgendaFailure(GoogleAgendaFailureKind.reconnect);
      }
      if (result.status < 200 || result.status >= 300) {
        _logger.warning('Google Agenda list failed: ${result.status}');
        throw const GoogleAgendaFailure(GoogleAgendaFailureKind.offline);
      }
      final page = parseGoogleAgendaPage(jsonDecode(result.body));
      events.addAll(page.events);
      pageToken = page.nextPageToken;
      if (pageToken == null) break;
    }
    if (events.length > _eventCap) {
      return events.sublist(0, _eventCap);
    }
    return events;
  }

  static String _rfc3339(DateTime local) {
    final offset = local.timeZoneOffset;
    final sign = offset.isNegative ? '-' : '+';
    final abs = offset.abs();
    final hours = abs.inHours.toString().padLeft(2, '0');
    final minutes = (abs.inMinutes % 60).toString().padLeft(2, '0');
    String two(int value) => value.toString().padLeft(2, '0');
    return '${local.year.toString().padLeft(4, '0')}-'
        '${two(local.month)}-${two(local.day)}'
        'T${two(local.hour)}:${two(local.minute)}:${two(local.second)}'
        '$sign$hours:$minutes';
  }
}

class PlayServicesGoogleAgendaAuth implements GoogleAgendaAuth {
  PlayServicesGoogleAgendaAuth({GoogleSignIn? signIn}) : _signIn = signIn;

  static const _scope = 'https://www.googleapis.com/auth/calendar.events.readonly';

  GoogleSignIn? _signIn;

  GoogleSignIn get _client => _signIn ??= GoogleSignIn(scopes: const [_scope]);

  @override
  Future<GoogleAgendaSession?> current() =>
      _session(() => _client.signInSilently());

  @override
  Future<GoogleAgendaSession?> connect() => _session(() => _client.signIn());

  Future<GoogleAgendaSession?> _session(
    Future<GoogleSignInAccount?> Function() load,
  ) async {
    try {
      final account = await load();
      if (account == null) return null;
      final auth = await account.authentication;
      final token = auth.accessToken;
      if (token == null || token.isEmpty) {
        throw const GoogleAgendaFailure(GoogleAgendaFailureKind.reconnect);
      }
      return GoogleAgendaSession(email: account.email, accessToken: token);
    } on GoogleAgendaFailure {
      rethrow;
    } catch (error) {
      throw GoogleAgendaFailure(classifyGoogleAgendaAuthError(error));
    }
  }

  @override
  Future<void> disconnect() async {
    await _client.disconnect();
  }
}

class HttpGoogleAgendaClient implements GoogleAgendaHttp {
  HttpGoogleAgendaClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<GoogleAgendaHttpResult> get(
    Uri uri, {
    required String accessToken,
  }) async {
    if (uri.host != 'www.googleapis.com' || uri.scheme != 'https') {
      throw const GoogleAgendaFailure(GoogleAgendaFailureKind.offline);
    }
    try {
      final response = await _client.get(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Accept': 'application/json',
        },
      );
      return GoogleAgendaHttpResult(
        status: response.statusCode,
        body: response.body,
      );
    } catch (_) {
      throw const GoogleAgendaFailure(GoogleAgendaFailureKind.offline);
    }
  }
}
