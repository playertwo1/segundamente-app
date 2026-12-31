import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/settings/widgets/model_stats_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _buildUsageRecord({
  required DateTime timestamp,
  required String agentName,
  required int promptTokens,
  required int completionTokens,
  required int cachedTokens,
  int thoughtTokens = 0,
  bool? cacheTokensIncludedInPrompt,
  String model = 'gemini-2.5-flash',
  String scene = 'chat',
  String sceneId = 'scene-1',
}) {
  final micros = timestamp.microsecondsSinceEpoch;
  final usage = <String, dynamic>{
    'prompt_tokens': promptTokens,
    'completion_tokens': completionTokens,
    'cached_tokens': cachedTokens,
    'thought_tokens': thoughtTokens,
    'total_tokens': promptTokens + completionTokens + thoughtTokens,
    if (cacheTokensIncludedInPrompt != null)
      'cache_tokens_included_in_prompt': cacheTokensIncludedInPrompt,
  };

  return {
    'scene': scene,
    'scene_id': sceneId,
    'created_at': micros,
    'updated_at': micros,
    'calls': [
      {
        'agent_name': agentName,
        'model': model,
        'timestamp': micros,
        'usage': usage,
      },
    ],
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final defaultRange = DateTimeRange(
    start: DateTime(2026, 11, 1),
    end: DateTime(2026, 11, 30),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  Future<void> pumpPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(MaterialApp(home: page));
    await tester.pump();
  }

  testWidgets('shows loading indicator while keeping date-range chip visible', (
    tester,
  ) async {
    final completer = Completer<List<Map<String, dynamic>>>();

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) =>
            completer.future,
      ),
    );

    expect(find.byType(AgentLogoLoading), findsOneWidget);
    expect(find.byKey(const ValueKey('model-stats-date-range-chip')),
        findsOneWidget);
    expect(find.text('2026-11-01 – 2026-11-30'), findsOneWidget);

    completer.complete(const []);
    await tester.pumpAndSettle();

    expect(find.byType(AgentLogoLoading), findsNothing);
    expect(find.text(UserStorage.l10n.noData), findsOneWidget);
  });

  testWidgets('renders inline error state with working retry button on failure',
      (tester) async {
    var attempts = 0;
    final sampleRecord = _buildUsageRecord(
      timestamp: DateTime(2026, 11, 15, 10, 30),
      agentName: 'SuperAgent',
      promptTokens: 200,
      completionTokens: 50,
      cachedTokens: 100,
      cacheTokensIncludedInPrompt: true,
    );

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async {
          attempts++;
          if (attempts == 1) {
            throw Exception('disk read failed');
          }
          return [sampleRecord];
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(attempts, 1);
    expect(
      find.byKey(const ValueKey('model-stats-error-message')),
      findsOneWidget,
    );
    expect(
      find.textContaining('disk read failed'),
      findsOneWidget,
    );
    expect(find.text(UserStorage.l10n.noData), findsNothing);

    final retryButton = find.byKey(const ValueKey('model-stats-retry-button'));
    expect(retryButton, findsOneWidget);
    expect(find.text(UserStorage.l10n.retry), findsOneWidget);

    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(
        find.byKey(const ValueKey('model-stats-error-message')), findsNothing);
    expect(find.text(UserStorage.l10n.totalCalls), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('shows consistent empty state across all four tabs', (
    tester,
  ) async {
    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async =>
            const [],
      ),
    );
    await tester.pumpAndSettle();

    // Overview tab
    expect(find.text(UserStorage.l10n.noData), findsOneWidget);
    expect(find.text(UserStorage.l10n.totalCalls), findsNothing);

    // Daily tab
    await tester.tap(find.text(UserStorage.l10n.daily));
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.noData), findsOneWidget);

    // By Agent tab
    await tester.tap(find.text(UserStorage.l10n.modelStatsByAgent));
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.noData), findsOneWidget);

    // Detail tab
    await tester.tap(find.text(UserStorage.l10n.detail));
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.noData), findsOneWidget);
  });

  testWidgets('date-range chip displays active range and reloads when changed',
      (tester) async {
    final requestedRanges = <DateTimeRange>[];
    final updatedRange = DateTimeRange(
      start: DateTime(2026, 11, 10),
      end: DateTime(2026, 11, 20),
    );

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        pickDateRange: (context, current) async => updatedRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async {
          if (startDate != null && endDate != null) {
            requestedRanges.add(DateTimeRange(start: startDate, end: endDate));
            // A record from the evening of the last day must be in.
            expect(endDate.hour, 23);
          }
          return const [];
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2026-11-01 – 2026-11-30'), findsOneWidget);
    expect(requestedRanges.map(DateUtils.datesOnly), [
      DateUtils.datesOnly(defaultRange),
    ]);

    await tester.tap(find.byKey(const ValueKey('model-stats-date-range-chip')));
    await tester.pumpAndSettle();

    expect(find.text('2026-11-10 – 2026-11-20'), findsOneWidget);
    expect(requestedRanges.map(DateUtils.datesOnly), [
      DateUtils.datesOnly(defaultRange),
      DateUtils.datesOnly(updatedRange),
    ]);
  });

  testWidgets(
      'computes consistent effective_prompt_tokens cache rate across all tabs',
      (tester) async {
    // When cache_tokens_included_in_prompt is false:
    // effective_prompt_tokens = prompt_tokens (100) + cached_tokens (100) = 200
    // cacheRate = 100 / 200 = 50.0% (NOT 100 / 100 = 100.0%).
    final record = _buildUsageRecord(
      timestamp: DateTime(2026, 11, 18, 9, 0),
      agentName: 'MemoryAgent',
      promptTokens: 100,
      completionTokens: 40,
      cachedTokens: 100,
      cacheTokensIncludedInPrompt: false,
    );

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async => [
          record,
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Overview
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('100.0%'), findsNothing);

    // Daily
    await tester.tap(find.text(UserStorage.l10n.daily));
    await tester.pumpAndSettle();
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('100.0%'), findsNothing);

    // By Agent
    await tester.tap(find.text(UserStorage.l10n.modelStatsByAgent));
    await tester.pumpAndSettle();
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('100.0%'), findsNothing);

    // Detail
    await tester.tap(find.text(UserStorage.l10n.detail));
    await tester.pumpAndSettle();
    expect(find.text('50.0%'), findsOneWidget);
    expect(find.text('100.0%'), findsNothing);
  });

  testWidgets('uses flat AMOLED containers with no Card widgets or BoxShadows',
      (tester) async {
    final record = _buildUsageRecord(
      timestamp: DateTime(2026, 11, 20, 14, 15),
      agentName: 'TimelineAgent',
      promptTokens: 400,
      completionTokens: 100,
      cachedTokens: 200,
      cacheTokensIncludedInPrompt: true,
    );

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async => [
          record,
        ],
      ),
    );
    await tester.pumpAndSettle();

    void expectFlatAmoledCards() {
      expect(find.byType(Card), findsNothing);
      final containers = tester.widgetList<Container>(find.byType(Container));
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(
            decoration.boxShadow == null || decoration.boxShadow!.isEmpty,
            isTrue,
            reason: 'AMOLED containers must not define BoxShadow',
          );
        }
      }
    }

    // Overview
    expectFlatAmoledCards();
    // Open rows with a thin divider, not filled cards (DESIGN.md).
    final statRows = tester.widgetList<Container>(find.byType(Container)).where(
        (c) =>
            c.decoration is BoxDecoration &&
            (c.decoration as BoxDecoration).color == null &&
            (c.decoration as BoxDecoration).border ==
                const Border(bottom: BorderSide(color: AppColors.divider)));
    expect(statRows, isNotEmpty);

    // Daily
    await tester.tap(find.text(UserStorage.l10n.daily));
    await tester.pumpAndSettle();
    expectFlatAmoledCards();

    // By Agent
    await tester.tap(find.text(UserStorage.l10n.modelStatsByAgent));
    await tester.pumpAndSettle();
    expectFlatAmoledCards();

    // Detail
    await tester.tap(find.text(UserStorage.l10n.detail));
    await tester.pumpAndSettle();
    expectFlatAmoledCards();

    // Open record calls bottom sheet and verify zero Card widgets there too
    await tester.tap(find.textContaining('chat'));
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNothing);
    expect(find.text('TimelineAgent'), findsOneWidget);
  });

  testWidgets(
      'keeps cache rate consistent when cache inclusion semantics are unknown',
      (tester) async {
    final record = _buildUsageRecord(
      timestamp: DateTime(2026, 11, 21, 11, 0),
      agentName: 'LegacyAgent',
      promptTokens: 100,
      completionTokens: 25,
      cachedTokens: 50,
      cacheTokensIncludedInPrompt: null,
    );

    await pumpPage(
      tester,
      ModelStatsPage(
        initialDateRange: defaultRange,
        loadUsages: ({DateTime? startDate, DateTime? endDate}) async => [
          record,
        ],
      ),
    );
    await tester.pumpAndSettle();

    // Overview
    expect(find.text('0.0%'), findsOneWidget);
    expect(find.text('50.0%'), findsNothing);

    // Daily
    await tester.tap(find.text(UserStorage.l10n.daily));
    await tester.pumpAndSettle();
    expect(find.text('0.0%'), findsOneWidget);
    expect(find.text('50.0%'), findsNothing);

    // By Agent
    await tester.tap(find.text(UserStorage.l10n.modelStatsByAgent));
    await tester.pumpAndSettle();
    expect(find.text('0.0%'), findsOneWidget);
    expect(find.text('50.0%'), findsNothing);

    // Detail
    await tester.tap(find.text(UserStorage.l10n.detail));
    await tester.pumpAndSettle();
    expect(find.text('0.0%'), findsOneWidget);
    expect(find.text('50.0%'), findsNothing);
  });
}
