enum GoogleAgendaLink {
  notConfigured,
  notConnected,
  reconnect,
  offline,
  empty,
  ready,
}

enum GoogleAgendaFailureKind { notConfigured, notConnected, reconnect, offline }

class GoogleAgendaFailure implements Exception {
  const GoogleAgendaFailure(this.kind);

  final GoogleAgendaFailureKind kind;

  @override
  String toString() => 'GoogleAgendaFailure(${kind.name})';
}

class GoogleAgendaEvent {
  const GoogleAgendaEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.allDay,
    this.timeZone,
  });

  final String id;
  final String title;

  /// Wall clock as returned (`YYYY-MM-DD` or RFC3339). Not converted.
  final String start;
  final bool allDay;
  final String? timeZone;
}

class GoogleAgendaSnapshot {
  const GoogleAgendaSnapshot({
    required this.link,
    this.accountEmail,
    this.stale = false,
    this.events = const [],
  });

  static const notConnected = GoogleAgendaSnapshot(
    link: GoogleAgendaLink.notConnected,
  );

  final GoogleAgendaLink link;
  final String? accountEmail;
  final bool stale;
  final List<GoogleAgendaEvent> events;

  bool get showEvents =>
      events.isNotEmpty &&
      (link == GoogleAgendaLink.ready ||
          (link == GoogleAgendaLink.offline && stale));
}

/// Clock label from the event string. Timed values keep the wall clock.
String googleAgendaWhen(GoogleAgendaEvent event) {
  if (event.allDay) return event.start;
  final match = RegExp(r'T(\d{2}):(\d{2})').firstMatch(event.start);
  if (match == null) return event.start;
  final clock = '${match.group(1)}:${match.group(2)}';
  final zone = event.timeZone;
  if (zone == null || zone.isEmpty) return clock;
  return '$clock $zone';
}

class GoogleAgendaPage {
  const GoogleAgendaPage({required this.events, this.nextPageToken});

  final List<GoogleAgendaEvent> events;
  final String? nextPageToken;
}

GoogleAgendaPage parseGoogleAgendaPage(Object? decoded) {
  if (decoded is! Map) {
    throw const GoogleAgendaFailure(GoogleAgendaFailureKind.offline);
  }
  final rawItems = decoded['items'];
  final events = <GoogleAgendaEvent>[];
  if (rawItems is List) {
    for (final item in rawItems) {
      if (item is! Map) continue;
      if (item['status'] == 'cancelled') continue;
      final id = item['id'];
      if (id is! String || id.isEmpty) continue;
      final start = item['start'];
      if (start is! Map) continue;
      final date = start['date'];
      final dateTime = start['dateTime'];
      final allDay = date is String && date.isNotEmpty;
      final value = allDay ? date : dateTime;
      if (value is! String || value.isEmpty) continue;
      final zone = start['timeZone'] ?? item['timeZone'];
      final summary = item['summary'];
      events.add(
        GoogleAgendaEvent(
          id: id,
          title: summary is String ? summary.trim() : '',
          start: value,
          allDay: allDay,
          timeZone: zone is String && zone.isNotEmpty ? zone : null,
        ),
      );
    }
  }
  final token = decoded['nextPageToken'];
  return GoogleAgendaPage(
    events: events,
    nextPageToken: token is String && token.isNotEmpty ? token : null,
  );
}

GoogleAgendaFailureKind classifyGoogleAgendaAuthError(Object error) {
  final text = error.toString();
  if (text.contains('ApiException: 10') ||
      text.contains('DEVELOPER_ERROR') ||
      text.contains('12500')) {
    return GoogleAgendaFailureKind.notConfigured;
  }
  if (text.contains('ApiException: 7') || text.contains('NETWORK_ERROR')) {
    return GoogleAgendaFailureKind.offline;
  }
  if (text.contains('ApiException: 4') || text.contains('SIGN_IN_REQUIRED')) {
    return GoogleAgendaFailureKind.notConnected;
  }
  return GoogleAgendaFailureKind.reconnect;
}
