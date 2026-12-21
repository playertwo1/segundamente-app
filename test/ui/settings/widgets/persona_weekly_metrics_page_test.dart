import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/persona_weekly_metrics.dart';
import 'package:memex/domain/use_cases/persona_weekly_metrics_aggregator.dart';
import 'package:memex/ui/settings/view_models/persona_weekly_metrics_viewmodel.dart';
import 'package:memex/ui/settings/widgets/persona_weekly_metrics_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  PersonaWeeklyMetricsReport buildEmptyReport() {
    return PersonaWeeklyMetricsAggregator.aggregate(
      userId: 'u_empty',
      now: DateTime(2026, 12, 18, 12, 0),
      windowDays: 7,
    );
  }

  PersonaWeeklyMetricsReport buildPopulatedReport() {
    final now = DateTime(2026, 12, 18, 12, 0);
    return PersonaWeeklyMetricsAggregator.aggregate(
      userId: 'u_pop',
      now: now,
      windowDays: 7,
      deliveries: [
        PersonaDeliveryMetricRecord(
          messageRefId: opaqueMetricHash('ep-nudge-1'),
          userId: 'u_pop',
          localDateKey: '2026-12-17',
          characterIdHash: opaqueMetricHash('luna'),
          kind: PersonaMessageKind.contextualNudge,
          deliveredOnAndroid: true,
          deliveryContext: PersonaDeliveryContext.androidBackground,
          notificationBlocked: false,
          timestamp: DateTime(2026, 12, 17, 9, 0),
        ),
        PersonaDeliveryMetricRecord(
          messageRefId: opaqueMetricHash('ep-greeting-1'),
          userId: 'u_pop',
          localDateKey: '2026-12-18',
          characterIdHash: opaqueMetricHash('luna'),
          kind: PersonaMessageKind.dailyGreeting,
          deliveredOnAndroid: true,
          deliveryContext: PersonaDeliveryContext.foregroundDirect,
          notificationBlocked: false,
          timestamp: DateTime(2026, 12, 18, 9, 0),
        ),
      ],
      interactions: [
        PersonaInteractionMetricRecord(
          messageRefId: opaqueMetricHash('ep-nudge-1'),
          userId: 'u_pop',
          messageKind: PersonaMessageKind.contextualNudge,
          isNotificationOpenOnly: false,
          returnAction: PersonaReturnAction.reply,
          timestamp: DateTime(2026, 12, 17, 9, 10),
        ),
        PersonaInteractionMetricRecord(
          messageRefId: opaqueMetricHash('ep-greeting-1'),
          userId: 'u_pop',
          messageKind: PersonaMessageKind.dailyGreeting,
          isNotificationOpenOnly: true,
          timestamp: DateTime(2026, 12, 18, 9, 5),
        ),
      ],
      relevanceSamples: [
        ContextRelevanceSampleRecord(
          sampleId: opaqueMetricHash('s1'),
          userId: 'u_pop',
          messageRefId: opaqueMetricHash('ep-nudge-1'),
          messageKind: PersonaMessageKind.contextualNudge,
          targetKind: PersonaContextTargetKind.note,
          rightTarget: true,
          clearWhyNow: true,
          timestamp: DateTime(2026, 12, 17, 9, 15),
        ),
        ContextRelevanceSampleRecord(
          sampleId: opaqueMetricHash('s2'),
          userId: 'u_pop',
          messageRefId: opaqueMetricHash('ep-greeting-1'),
          messageKind: PersonaMessageKind.dailyGreeting,
          targetKind: PersonaContextTargetKind.none,
          rightTarget: false,
          clearWhyNow: true,
          timestamp: DateTime(2026, 12, 18, 9, 15),
        ),
      ],
      reminderDeliveries: [
        ReminderDeliveryMetricRecord(
          occurrenceKey: opaqueMetricHash('occ-1'),
          userId: 'u_pop',
          taskIdHash: opaqueMetricHash('task-1'),
          scheduledAt: DateTime(2026, 12, 18, 8, 0),
          observedAt: DateTime(2026, 12, 18, 8, 0, 30),
          status: ReminderDeliveryStatus.onTime,
          latenessMs: 30000,
        ),
      ],
      reminderOpens: [
        ReminderOpenMetricRecord(
          userId: 'u_pop',
          requestedTaskIdHash: opaqueMetricHash('task-1'),
          openedTaskIdHash: opaqueMetricHash('task-1'),
          occurrenceKey: opaqueMetricHash('occ-1'),
          outcome: ReminderTargetOpenOutcome.openedCorrectTarget,
          timestamp: DateTime(2026, 12, 18, 8, 1),
        ),
      ],
      feedbackAdaptations: [
        FeedbackAdaptationRecord(
          directiveId: opaqueMetricHash('dir-1'),
          userId: 'u_pop',
          type: FeedbackDirectiveType.snooze,
          scopeKeyHash: opaqueMetricHash('scope-1'),
          honored: true,
          evaluatedAt: DateTime(2026, 12, 18, 10, 0),
        ),
      ],
    );
  }

  testWidgets(
      'renders empty baseline state without hardcoded target percentages',
      (tester) async {
    final report = buildEmptyReport();
    final vm = PersonaWeeklyMetricsViewModel(
      router: _FakeMetricsRouter(Ok(report)),
    );
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaWeeklyMetricsPage(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(
        find.text(l10n.personaWeeklyMetricsStatusInsufficient), findsOneWidget);
    expect(find.text(l10n.personaWeeklyMetricsBaselineNote), findsOneWidget);
    expect(
        find.text(l10n.personaWeeklyMetricsSectionDailyReach), findsOneWidget);
    expect(
      find.text(l10n.personaWeeklyMetricsSectionMeaningfulReturn),
      findsOneWidget,
    );

    // Scroll to verify sections 3, 4, and 5 also render.
    await tester.scrollUntilVisible(
      find.text(l10n.personaWeeklyMetricsSectionContextRelevance),
      200,
    );
    expect(
      find.text(l10n.personaWeeklyMetricsSectionContextRelevance),
      findsOneWidget,
    );
    expect(
      find.text(l10n.personaWeeklyMetricsNoRelevanceSamples),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text(l10n.personaWeeklyMetricsSectionFeedbackAdaptation),
      200,
    );
    expect(
      find.text(l10n.personaWeeklyMetricsSectionReminderReliability),
      findsOneWidget,
    );
    expect(
      find.text(l10n.personaWeeklyMetricsSectionFeedbackAdaptation),
      findsOneWidget,
    );
  });

  testWidgets(
      'renders populated report with contextual_nudge vs daily_greeting separation and copies exact Markdown',
      (tester) async {
    final report = buildPopulatedReport();
    final vm = PersonaWeeklyMetricsViewModel(
      router: _FakeMetricsRouter(Ok(report)),
    );
    addTearDown(vm.dispose);

    String? clipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    String? sharedText;
    String? sharedSubject;

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaWeeklyMetricsPage(
          viewModel: vm,
          onShareMarkdown: (markdown, {subject}) async {
            sharedText = markdown;
            sharedSubject = subject;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(
        find.text(l10n.personaWeeklyMetricsStatusEstablishing), findsOneWidget);

    // Tap Copy Markdown and verify exact clipboard content and confirmation snackbar.
    await tester
        .tap(find.byKey(const ValueKey('weekly_metrics_copy_markdown')));
    await tester.pumpAndSettle();

    expect(clipboardText, equals(report.toSummaryMarkdown()));
    expect(clipboardText, contains('contextual_nudge'));
    expect(clipboardText, contains('daily_greeting'));
    expect(find.text(l10n.personaWeeklyMetricsCopiedSnackbar), findsOneWidget);

    // Tap Share and verify exact Markdown is forwarded.
    await tester
        .tap(find.byKey(const ValueKey('weekly_metrics_share_markdown')));
    await tester.pumpAndSettle();

    expect(sharedText, equals(report.toSummaryMarkdown()));
    expect(sharedSubject, equals(l10n.personaWeeklyMetricsTitle));

    // Verify contextual_nudge and daily_greeting separation in section 2.
    expect(find.text(l10n.personaWeeklyMetricsContextualNudge), findsWidgets);
    expect(find.text(l10n.personaWeeklyMetricsDailyGreeting), findsWidgets);
    expect(find.text('1/1 (100.0%)'), findsWidgets);
    expect(find.text('0/1 (0.0%)'), findsWidgets);

    // Scroll to verify section 3 (Context Relevance) also separates both kinds.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('weekly_metrics_section_context_relevance')),
      200,
    );
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('weekly_metrics_section_context_relevance'),
        ),
        matching: find.text(l10n.personaWeeklyMetricsContextualNudge),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(
          const ValueKey('weekly_metrics_section_context_relevance'),
        ),
        matching: find.text(l10n.personaWeeklyMetricsDailyGreeting),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'AppBar refresh button disables and shows progress while reloading',
      (tester) async {
    final report = buildPopulatedReport();
    final secondLoad = Completer<Result<PersonaWeeklyMetricsReport>>();
    var loadCount = 0;
    final router = _QueuedMetricsRouter((_) {
      loadCount++;
      if (loadCount == 1) {
        return Future.value(Ok(report));
      }
      return secondLoad.future;
    });
    final vm = PersonaWeeklyMetricsViewModel(router: router);
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaWeeklyMetricsPage(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();
    expect(loadCount, 1);

    final refreshFinder = find.byKey(const ValueKey('weekly_metrics_refresh'));
    expect(tester.widget<IconButton>(refreshFinder).onPressed, isNotNull);
    expect(
      find.descendant(of: refreshFinder, matching: find.byIcon(Icons.refresh)),
      findsOneWidget,
    );

    // Trigger refresh and verify disabled state + inline spinner.
    await tester.tap(refreshFinder);
    await tester.pump();

    expect(loadCount, 2);
    expect(tester.widget<IconButton>(refreshFinder).onPressed, isNull);
    expect(
      find.descendant(
        of: refreshFinder,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    // Tapping again while loading does not invoke another load.
    await tester.tap(refreshFinder, warnIfMissed: false);
    await tester.pump();
    expect(loadCount, 2);

    // Complete refresh and verify button re-enables with refresh icon.
    secondLoad.complete(Ok(report));
    await tester.pumpAndSettle();

    expect(tester.widget<IconButton>(refreshFinder).onPressed, isNotNull);
    expect(
      find.descendant(of: refreshFinder, matching: find.byIcon(Icons.refresh)),
      findsOneWidget,
    );
  });

  testWidgets(
      'shows inline error banner with retry over cached report when refresh fails',
      (tester) async {
    final report = buildPopulatedReport();
    var loadCount = 0;
    final router = _QueuedMetricsRouter((_) async {
      loadCount++;
      if (loadCount == 2) {
        return Error(StateError('refresh failed'));
      }
      return Ok(report);
    });
    final vm = PersonaWeeklyMetricsViewModel(router: router);
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaWeeklyMetricsPage(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    expect(
      find.byKey(const ValueKey('weekly_metrics_refresh_error_banner')),
      findsNothing,
    );

    // Trigger a failing refresh.
    await tester.tap(find.byKey(const ValueKey('weekly_metrics_refresh')));
    await tester.pumpAndSettle();

    // Cached report remains visible alongside the inline error banner + retry.
    expect(
      find.byKey(const ValueKey('weekly_metrics_refresh_error_banner')),
      findsOneWidget,
    );
    expect(find.text(l10n.personaWeeklyMetricsRefreshError), findsOneWidget);
    expect(
      find.byKey(const ValueKey('weekly_metrics_refresh_retry')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('weekly_metrics_baseline_card')),
      findsOneWidget,
    );

    // Tap Retry and verify the banner clears on success.
    await tester
        .tap(find.byKey(const ValueKey('weekly_metrics_refresh_retry')));
    await tester.pumpAndSettle();

    expect(loadCount, 3);
    expect(
      find.byKey(const ValueKey('weekly_metrics_refresh_error_banner')),
      findsNothing,
    );
  });

  testWidgets(
      'surfaces error SnackBars when copy or share throws and guards concurrent exports',
      (tester) async {
    final report = buildPopulatedReport();
    final vm = PersonaWeeklyMetricsViewModel(
      router: _FakeMetricsRouter(Ok(report)),
    );
    addTearDown(vm.dispose);

    final copyCompleter = Completer<void>();
    var copyCalls = 0;
    var shareCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: PersonaWeeklyMetricsPage(
          viewModel: vm,
          onCopyMarkdown: (_) {
            copyCalls++;
            return copyCompleter.future;
          },
          onShareMarkdown: (_, {subject}) async {
            shareCalls++;
            throw StateError('share unavailable');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final l10n = UserStorage.l10n;
    final copyFinder =
        find.byKey(const ValueKey('weekly_metrics_copy_markdown'));
    final shareFinder =
        find.byKey(const ValueKey('weekly_metrics_share_markdown'));

    // Start copy and tap again while in flight; second tap is ignored.
    await tester.tap(copyFinder);
    await tester.pump();
    await tester.tap(copyFinder, warnIfMissed: false);
    await tester.pump();
    expect(copyCalls, 1);

    // Fail the in-flight copy and verify error SnackBar appears without crashing.
    copyCompleter.completeError(StateError('clipboard denied'));
    await tester.pumpAndSettle();

    expect(find.text(l10n.personaWeeklyMetricsCopyError), findsOneWidget);

    // Trigger throwing share and verify error SnackBar appears.
    ScaffoldMessenger.of(tester.element(shareFinder)).clearSnackBars();
    await tester.pump();
    await tester.tap(shareFinder);
    await tester.pumpAndSettle();

    expect(shareCalls, 1);
    expect(find.text(l10n.personaWeeklyMetricsShareError), findsOneWidget);
  });
}

class _QueuedMetricsRouter implements MemexRouter {
  _QueuedMetricsRouter(this._loader);

  final Future<Result<PersonaWeeklyMetricsReport>> Function(int windowDays)
      _loader;

  @override
  Future<Result<PersonaWeeklyMetricsReport>> getPersonaWeeklyMetricsReport({
    DateTime? now,
    int windowDays = 7,
  }) =>
      _loader(windowDays);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMetricsRouter implements MemexRouter {
  _FakeMetricsRouter(this.result);

  final Result<PersonaWeeklyMetricsReport> result;

  @override
  Future<Result<PersonaWeeklyMetricsReport>> getPersonaWeeklyMetricsReport({
    DateTime? now,
    int windowDays = 7,
  }) async =>
      result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
