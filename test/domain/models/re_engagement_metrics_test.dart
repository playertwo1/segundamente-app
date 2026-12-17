import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/re_engagement_metrics.dart';

void main() {
  group('ReEngagementMetricsSchemaGuard', () {
    Map<String, dynamic> validBasePayload() {
      return {
        'schema_version': kReEngagementMetricsSchemaVersion,
        'event_id': 'evt_001',
        'family': ReEngagementEventFamily.personaDelivery.wireValue,
        'occurred_at_utc': '2026-05-01T12:00:00.000Z',
        'occurred_at_local': '2026-05-01T09:00:00-03:00',
        'local_date_key': '2026-05-01',
        'timezone_offset_minutes': -180,
        'message_kind': PersonaMessageKind.contextualNudge.wireValue,
        'episode_id': 'daily_persona:user1:2026-05-01',
        'character_id': 'char_luna',
        'fact_id': '2026/05/01.md#ts_1',
        'outcome': PersonaDeliveryOutcome.delivered.wireValue,
        'screen_locked': true,
        'has_reference_link': true,
      };
    }

    test('accepts valid ID-only payloads with Memex fact and episode IDs', () {
      final payload = validBasePayload();
      expect(
        () => ReEngagementMetricsSchemaGuard.validatePayload(payload),
        returnsNormally,
      );

      final parsed = ReEngagementMetricEvent.fromJson(payload);
      expect(parsed.schemaVersion, kReEngagementMetricsSchemaVersion);
      expect(parsed.family, ReEngagementEventFamily.personaDelivery);
      expect(parsed.messageKind, PersonaMessageKind.contextualNudge);
      expect(parsed.episodeId, 'daily_persona:user1:2026-05-01');
      expect(parsed.factId, '2026/05/01.md#ts_1');
      expect(parsed.screenLocked, isTrue);
      expect(parsed.hasReferenceLink, isTrue);
      expect(parsed.toJson(), equals(payload));
    });

    for (final forbiddenField in [
      'text',
      'body',
      'content',
      'title',
      'description',
      'message',
      'note',
      'notes',
      'summary',
      'snippet',
      'prompt',
      'reply',
      'card_title',
      'cardTitle',
      'todo_title',
      'todoTitle',
      'chat_body',
      'raw_text',
      'fact',
      'transcript',
      'metadata',
      'payload',
    ]) {
      test('rejects forbidden free-text field "$forbiddenField"', () {
        final payload = {
          ...validBasePayload(),
          forbiddenField: 'Private journal note about therapy',
        };
        expect(
          () => ReEngagementMetricsSchemaGuard.validatePayload(payload),
          throwsA(
            isA<ReEngagementMetricsSchemaException>().having(
              (e) => e.field,
              'field',
              forbiddenField,
            ),
          ),
        );
      });
    }

    test('rejects arbitrary unknown keys and nested structures', () {
      final unknownKeyPayload = {
        ...validBasePayload(),
        'custom_freeform': 'secret',
      };
      expect(
        () => ReEngagementMetricsSchemaGuard.validatePayload(unknownKeyPayload),
        throwsA(isA<ReEngagementMetricsSchemaException>()),
      );

      final nestedMapPayload = {
        ...validBasePayload(),
        'episode_id': {'nested': 'value'},
      };
      expect(
        () => ReEngagementMetricsSchemaGuard.validatePayload(nestedMapPayload),
        throwsA(isA<ReEngagementMetricsSchemaException>()),
      );
    });

    test('rejects free-text sentences smuggled into opaque ID fields', () {
      for (final idField in [
        'event_id',
        'episode_id',
        'character_id',
        'task_id',
        'fact_id',
      ]) {
        final payload = {
          ...validBasePayload(),
          idField: 'Buy milk and call doctor tomorrow',
        };
        expect(
          () => ReEngagementMetricsSchemaGuard.validatePayload(payload),
          throwsA(
            isA<ReEngagementMetricsSchemaException>().having(
              (e) => e.field,
              'field',
              idField,
            ),
          ),
        );
      }

      final newlineIdPayload = {
        ...validBasePayload(),
        'episode_id': 'ep_1\nsecret_line',
      };
      expect(
        () => ReEngagementMetricsSchemaGuard.validatePayload(newlineIdPayload),
        throwsA(isA<ReEngagementMetricsSchemaException>()),
      );
    });

    test('rejects invalid outcome for event family', () {
      final payload = {
        ...validBasePayload(),
        'family': ReEngagementEventFamily.meaningfulReturn.wireValue,
        'outcome': NotificationOpenOutcome.notificationOpenOnly.wireValue,
      };
      expect(
        () => ReEngagementMetricsSchemaGuard.validatePayload(payload),
        throwsA(
          isA<ReEngagementMetricsSchemaException>().having(
            (e) => e.field,
            'field',
            'outcome',
          ),
        ),
      );
    });

    test('round-trips all event families cleanly', () {
      final ts = DateTime.utc(2026, 5, 2, 14, 30);
      final events = [
        ReEngagementMetricEvent.create(
          eventId: 'e1',
          family: ReEngagementEventFamily.personaDelivery,
          timestamp: ts,
          outcome: PersonaDeliveryOutcome.delivered.wireValue,
          messageKind: PersonaMessageKind.dailyGreeting,
          episodeId: 'ep_1',
          characterId: 'char_1',
          screenLocked: false,
          hasReferenceLink: false,
        ),
        ReEngagementMetricEvent.create(
          eventId: 'e2',
          family: ReEngagementEventFamily.notificationOpen,
          timestamp: ts,
          outcome: NotificationOpenOutcome.notificationOpenOnly.wireValue,
          messageKind: PersonaMessageKind.dailyGreeting,
          episodeId: 'ep_1',
        ),
        ReEngagementMetricEvent.create(
          eventId: 'e3',
          family: ReEngagementEventFamily.meaningfulReturn,
          timestamp: ts,
          outcome: MeaningfulReturnAction.noteRevisit.wireValue,
          episodeId: 'ep_1',
          factId: '2026/05/02.md#ts_1',
        ),
        ReEngagementMetricEvent.create(
          eventId: 'e4',
          family: ReEngagementEventFamily.contextRelevance,
          timestamp: ts,
          outcome: ContextRelevanceOutcome.thumbsUp.wireValue,
          episodeId: 'ep_1',
          isRelevant: true,
          hasReferenceLink: true,
        ),
        ReEngagementMetricEvent.create(
          eventId: 'e5',
          family: ReEngagementEventFamily.reminderLifecycle,
          timestamp: ts,
          outcome: ReminderLifecycleOutcome.deliveredOnTime.wireValue,
          taskId: 'todo_42',
          scheduledAtUtc: ts.subtract(const Duration(seconds: 5)),
          deliveryDeltaSeconds: 5,
        ),
        ReEngagementMetricEvent.create(
          eventId: 'e6',
          family: ReEngagementEventFamily.feedbackAdaptation,
          timestamp: ts,
          outcome: FeedbackAdaptationOutcome.quietHoursSuppressed.wireValue,
          taskId: 'todo_42',
          withinQuietHours: true,
          preferenceCompliant: true,
        ),
      ];

      for (final event in events) {
        final json = event.toJson();
        final decoded = ReEngagementMetricEvent.fromJson(json);
        expect(decoded.toJson(), equals(json));
      }
    });
  });
}
