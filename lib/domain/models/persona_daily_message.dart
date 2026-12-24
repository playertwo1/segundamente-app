import 'package:memex/domain/models/persona_weekly_metrics.dart';

/// Configuration for the daily persona message pilot.
class PersonaDailyMessageSettings {
  const PersonaDailyMessageSettings({
    this.enabled = false,
    this.characterId,
    this.hour = 9,
    this.minute = 0,
  });

  final bool enabled;
  final String? characterId;
  final int hour;
  final int minute;

  PersonaDailyMessageSettings copyWith({
    bool? enabled,
    String? characterId,
    bool clearCharacterId = false,
    int? hour,
    int? minute,
  }) {
    return PersonaDailyMessageSettings(
      enabled: enabled ?? this.enabled,
      characterId: clearCharacterId ? null : (characterId ?? this.characterId),
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        if (characterId != null) 'characterId': characterId,
        'hour': hour,
        'minute': minute,
      };

  factory PersonaDailyMessageSettings.fromJson(Map<String, dynamic> json) {
    final rawHour = json['hour'];
    final rawMinute = json['minute'];
    return PersonaDailyMessageSettings(
      enabled: json['enabled'] == true,
      characterId: json['characterId'] as String?,
      hour: rawHour is int ? rawHour.clamp(0, 23) : 9,
      minute: rawMinute is int ? rawMinute.clamp(0, 59) : 0,
    );
  }
}

/// Source used to produce a daily persona message.
enum PersonaDailyMessageSource {
  contextAi('context_ai'),
  localFallback('local_fallback'),
  initiative('initiative');

  const PersonaDailyMessageSource(this.wireValue);
  final String wireValue;

  static PersonaDailyMessageSource fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => PersonaDailyMessageSource.localFallback,
    );
  }
}

/// Persisted delivery/reconciliation state for one profile and local date.
class PersonaDailyDeliveryRecord {
  const PersonaDailyDeliveryRecord({
    required this.profileDateKey,
    required this.userId,
    required this.localDateKey,
    required this.characterId,
    required this.episodeId,
    required this.historySaved,
    required this.notificationPosted,
    required this.notificationBlocked,
    required this.source,
    required this.timezoneOffsetMinutes,
    required this.updatedAt,
    this.messageId,
    this.factId,
    this.deliveryContext = PersonaDeliveryContext.foregroundDirect,
    this.initiativeNotifiedAt = const [],
  });

  final String profileDateKey;
  final String userId;
  final String localDateKey;
  final String characterId;
  final String episodeId;
  final int? messageId;
  final bool historySaved;
  final bool notificationPosted;
  final bool notificationBlocked;
  final PersonaDailyMessageSource source;
  final String? factId;
  final int timezoneOffsetMinutes;
  final DateTime updatedAt;
  final PersonaDeliveryContext deliveryContext;

  /// When character initiatives notified on this day.
  final List<DateTime> initiativeNotifiedAt;

  /// [initiativeNotifiedAt], with the update time standing in for records
  /// written before the list existed.
  List<DateTime> get notifiedInitiatives =>
      source == PersonaDailyMessageSource.initiative &&
              notificationPosted &&
              initiativeNotifiedAt.isEmpty
          ? [updatedAt]
          : initiativeNotifiedAt;

  /// Every persona notification of this day, the daily message included.
  List<DateTime> get notifiedAt => [
        if (notificationPosted &&
            source != PersonaDailyMessageSource.initiative)
          updatedAt,
        ...notifiedInitiatives,
      ];

  /// Explicit classification separating contextual nudges from fallback daily
  /// greetings.
  PersonaMessageKind get kind =>
      source == PersonaDailyMessageSource.contextAi ||
              source == PersonaDailyMessageSource.initiative
          ? PersonaMessageKind.contextualNudge
          : PersonaMessageKind.dailyGreeting;

  PersonaDailyDeliveryRecord copyWith({
    int? messageId,
    bool? historySaved,
    bool? notificationPosted,
    bool? notificationBlocked,
    PersonaDailyMessageSource? source,
    String? factId,
    int? timezoneOffsetMinutes,
    DateTime? updatedAt,
    PersonaDeliveryContext? deliveryContext,
    List<DateTime>? initiativeNotifiedAt,
  }) {
    return PersonaDailyDeliveryRecord(
      profileDateKey: profileDateKey,
      userId: userId,
      localDateKey: localDateKey,
      characterId: characterId,
      episodeId: episodeId,
      messageId: messageId ?? this.messageId,
      historySaved: historySaved ?? this.historySaved,
      notificationPosted: notificationPosted ?? this.notificationPosted,
      notificationBlocked: notificationBlocked ?? this.notificationBlocked,
      source: source ?? this.source,
      factId: factId ?? this.factId,
      timezoneOffsetMinutes:
          timezoneOffsetMinutes ?? this.timezoneOffsetMinutes,
      updatedAt: updatedAt ?? this.updatedAt,
      deliveryContext: deliveryContext ?? this.deliveryContext,
      initiativeNotifiedAt: initiativeNotifiedAt ?? this.initiativeNotifiedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'profileDateKey': profileDateKey,
        'userId': userId,
        'localDateKey': localDateKey,
        'characterId': characterId,
        'episodeId': episodeId,
        if (messageId != null) 'messageId': messageId,
        'historySaved': historySaved,
        'notificationPosted': notificationPosted,
        'notificationBlocked': notificationBlocked,
        'source': source.wireValue,
        'kind': kind.wireValue,
        'deliveryContext': deliveryContext.wireValue,
        if (factId != null) 'factId': factId,
        'timezoneOffsetMinutes': timezoneOffsetMinutes,
        'updatedAt': updatedAt.toIso8601String(),
        if (initiativeNotifiedAt.isNotEmpty)
          'initiativeNotifiedAt': [
            for (final time in initiativeNotifiedAt) time.toIso8601String(),
          ],
      };

  factory PersonaDailyDeliveryRecord.fromJson(Map<String, dynamic> json) {
    final rawMessageId = json['messageId'];
    final rawOffset = json['timezoneOffsetMinutes'];
    return PersonaDailyDeliveryRecord(
      profileDateKey: json['profileDateKey'] as String? ?? '',
      userId: json['userId'] as String? ?? '',
      localDateKey: json['localDateKey'] as String? ?? '',
      characterId: json['characterId'] as String? ?? '',
      episodeId: json['episodeId'] as String? ?? '',
      messageId: rawMessageId is num ? rawMessageId.toInt() : null,
      historySaved: json['historySaved'] == true,
      notificationPosted: json['notificationPosted'] == true,
      notificationBlocked: json['notificationBlocked'] == true,
      source: PersonaDailyMessageSource.fromWire(json['source'] as String?),
      factId: json['factId'] as String?,
      timezoneOffsetMinutes: rawOffset is num ? rawOffset.toInt() : 0,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      deliveryContext: PersonaDeliveryContext.fromWire(
        json['deliveryContext'] as String?,
      ),
      initiativeNotifiedAt: [
        if (json['initiativeNotifiedAt'] case final List<dynamic> times)
          for (final time in times)
            if (DateTime.tryParse('$time') case final DateTime parsed) parsed,
      ],
    );
  }
}

/// Current Android notification permission and channel state for persona messages.
class PersonaDailyNotificationStatus {
  const PersonaDailyNotificationStatus({
    required this.notificationsEnabled,
    required this.channelEnabled,
    this.isSupported = true,
  });

  final bool notificationsEnabled;
  final bool channelEnabled;
  final bool isSupported;

  bool get canPost => isSupported && notificationsEnabled && channelEnabled;
}

/// Type of local context item selected for a daily persona message.
enum PersonaDailyContextKind {
  note('note'),
  commitment('commitment');

  const PersonaDailyContextKind(this.wireValue);
  final String wireValue;

  static PersonaDailyContextKind fromWire(String? value) {
    return values.firstWhere(
      (item) => item.wireValue == value,
      orElse: () => PersonaDailyContextKind.note,
    );
  }
}

/// Persisted record of a recently nudged context item for cooldown filtering.
class PersonaDailyNudgedEntry {
  const PersonaDailyNudgedEntry({
    required this.factId,
    required this.updatedAt,
    required this.nudgedAt,
  });

  final String factId;
  final DateTime updatedAt;
  final DateTime nudgedAt;

  Map<String, dynamic> toJson() => {
        'factId': factId,
        'updatedAt': updatedAt.toIso8601String(),
        'nudgedAt': nudgedAt.toIso8601String(),
      };

  factory PersonaDailyNudgedEntry.fromJson(Map<String, dynamic> json) {
    return PersonaDailyNudgedEntry(
      factId: json['factId'] as String? ?? '',
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      nudgedAt: DateTime.tryParse(json['nudgedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }
}

/// Authorized local memory/card or commitment candidate used to ground a daily persona question.
class PersonaDailyContextCandidate {
  const PersonaDailyContextCandidate({
    required this.factId,
    required this.summary,
    required this.timestamp,
    this.title,
    this.taskId,
    this.updatedAt,
    this.kind = PersonaDailyContextKind.note,
    this.whyNowSignal,
    this.score = 0,
    this.hasCardOrigin = true,
  });

  final String factId;
  final String? title;
  final String summary;
  final DateTime timestamp;
  final String? taskId;
  final DateTime? updatedAt;
  final PersonaDailyContextKind kind;
  final String? whyNowSignal;
  final int score;
  final bool hasCardOrigin;

  DateTime get effectiveUpdatedAt => updatedAt ?? timestamp;
}

/// Result of a single scheduled or reconciled daily persona evaluation.
enum PersonaDailyRunOutcome {
  disabled,
  noCharacter,
  beforeScheduledTime,
  deferredSilenced,
  alreadyDeliveredToday,
  reconciledNotification,
  deliveredWithContext,
  deliveredWithFallback,
  savedHistoryNotificationBlocked,
  failed,
}
