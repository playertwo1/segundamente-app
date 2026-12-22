import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/user_stats_model.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/settings/view_models/journaling_stats_viewmodel.dart';
import 'package:memex/ui/settings/widgets/journaling_stats_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final fixedNow = DateTime(2026, 11, 20);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await initializeDateFormatting('en');
    await initializeDateFormatting('pt');
  });

  testWidgets('renders loading state while snapshot is in flight',
      (tester) async {
    final completer = Completer<Result<UserStatsSnapshot>>();
    final router = _FakeStatsRouter(onFetch: (_) => completer.future);
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pump();

    expect(
        find.byKey(const ValueKey('journaling_stats_loading')), findsOneWidget);

    completer.complete(
      Ok(UserStatsSnapshot.empty(
          UserStatsDateRange.lastDays(30, now: fixedNow))),
    );
    await tester.pumpAndSettle();

    expect(
        find.byKey(const ValueKey('journaling_stats_loading')), findsNothing);
    expect(find.byKey(const ValueKey('journaling_stats_empty_message')),
        findsOneWidget);
  });

  testWidgets('renders calm empty state for zero-entry users with no NaN',
      (tester) async {
    final router = _FakeStatsRouter(
      onFetch: (range) async => Ok(UserStatsSnapshot.empty(range)),
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journaling_stats_empty_message')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_activity_chart')),
        findsNothing);
    expect(find.textContaining('NaN'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'renders populated metrics, sources, tags, and updates on 7d/30d/90d switch',
      (tester) async {
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (range.dayCount == 7) {
          return Ok(_populatedSnapshot(
            range,
            streak: 4,
            activeDays: 5,
            inputs: 9,
            words: 1240,
            textInputs: 6,
            imageInputs: 2,
            audioInputs: 1,
            tags: const [UserStatsTopTag(label: 'reflection', count: 4)],
          ));
        }
        if (range.dayCount == 90) {
          return Ok(_populatedSnapshot(
            range,
            streak: 4,
            activeDays: 42,
            inputs: 88,
            words: 15200,
            textInputs: 60,
            imageInputs: 18,
            audioInputs: 10,
            tags: const [
              UserStatsTopTag(label: 'work', count: 20),
              UserStatsTopTag(label: 'health', count: 12),
            ],
          ));
        }
        return Ok(_populatedSnapshot(
          range,
          streak: 4,
          activeDays: 14,
          inputs: 26,
          words: 4820,
          textInputs: 18,
          imageInputs: 5,
          audioInputs: 3,
          tags: const [
            UserStatsTopTag(label: 'journal', count: 11),
            UserStatsTopTag(label: 'ideas', count: 6),
          ],
        ));
      },
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // 30d default populated state
    expect(find.text('4 days'), findsOneWidget);
    expect(find.text('14 days'), findsOneWidget);
    expect(find.text('26'), findsOneWidget);
    expect(find.text('4,820'), findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_activity_chart')),
        findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('journal · 11'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text('journal · 11'), findsOneWidget);
    expect(find.text('ideas · 6'), findsOneWidget);

    // Switch to 7d
    await tester.tap(find.byKey(const ValueKey('journaling_stats_range_7d')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('reflection · 4'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('reflection · 4'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 600));
    await tester.pumpAndSettle();
    expect(find.text('5 days'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);

    // Switch to 90d
    await tester.tap(find.byKey(const ValueKey('journaling_stats_range_90d')));
    await tester.pumpAndSettle();
    expect(find.text('42 days'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
    expect(find.text('15,200'), findsOneWidget);
    expect(find.text('Entries per week'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('work · 20'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('work · 20'), findsOneWidget);
  });

  testWidgets('renders encouraging copy for first-day journaling state',
      (tester) async {
    final router = _FakeStatsRouter(
      onFetch: (range) async => Ok(_populatedSnapshot(
        range,
        streak: 1,
        activeDays: 1,
        inputs: 1,
        words: 85,
        textInputs: 1,
        imageInputs: 0,
        audioInputs: 0,
        tags: const [],
      )),
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 day'), findsNWidgets(2));
    expect(find.byKey(const ValueKey('journaling_stats_first_day_note')),
        findsOneWidget);
  });

  testWidgets('renders error state and recovers on retry', (tester) async {
    var shouldFail = true;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (shouldFail) return Error(Exception('boom'));
        return Ok(_populatedSnapshot(
          range,
          streak: 2,
          activeDays: 2,
          inputs: 3,
          words: 310,
          textInputs: 3,
          imageInputs: 0,
          audioInputs: 0,
          tags: const [],
        ));
      },
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journaling_stats_error_message')),
        findsOneWidget);

    shouldFail = false;
    await tester
        .tap(find.byKey(const ValueKey('journaling_stats_retry_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journaling_stats_error_message')),
        findsNothing);
    expect(find.text('310'), findsOneWidget);
  });

  testWidgets(
      'renders localized Portuguese labels at 1.5x scale without overflow',
      (tester) async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();

    const viewport = Size(360, 800);
    await tester.binding.setSurfaceSize(viewport);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = _FakeStatsRouter(
      onFetch: (range) async => Ok(_populatedSnapshot(
        range,
        streak: 3,
        activeDays: 8,
        inputs: 12,
        words: 1900,
        textInputs: 8,
        imageInputs: 3,
        audioInputs: 1,
        tags: const [UserStatsTopTag(label: 'diario', count: 5)],
      )),
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('pt'),
        textScaler: const TextScaler.linear(1.5),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Estatísticas do diário'), findsOneWidget);
    expect(find.text('Sequência atual'), findsOneWidget);
    expect(find.text('Dias ativos'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Formatos de registro'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Formatos de registro'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'range-switch failure hides previous 30d metrics, shows error state, and recovers on retry',
      (tester) async {
    var fail7d = true;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (range.dayCount == 7) {
          if (fail7d) return Error(Exception('storage read failed'));
          return Ok(_populatedSnapshot(
            range,
            streak: 4,
            activeDays: 5,
            inputs: 9,
            words: 1240,
            textInputs: 6,
            imageInputs: 2,
            audioInputs: 1,
            tags: const [UserStatsTopTag(label: 'reflection', count: 4)],
          ));
        }
        return Ok(_populatedSnapshot(
          range,
          streak: 4,
          activeDays: 14,
          inputs: 26,
          words: 4820,
          textInputs: 18,
          imageInputs: 5,
          audioInputs: 3,
          tags: const [UserStatsTopTag(label: 'journal', count: 11)],
        ));
      },
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    // 30-day metrics are loaded.
    expect(find.text('4,820'), findsOneWidget);
    expect(find.text('14 days'), findsOneWidget);

    // Switch to 7-day range while storage read fails.
    await tester.tap(find.byKey(const ValueKey('journaling_stats_range_7d')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journaling_stats_error_message')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_retry_button')),
        findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_refresh_error_banner')),
        findsNothing);
    // Previous 30-day metrics must NOT be rendered under the 7-day pill.
    expect(find.text('4,820'), findsNothing);
    expect(find.text('14 days'), findsNothing);

    // Recover on Retry.
    fail7d = false;
    await tester
        .tap(find.byKey(const ValueKey('journaling_stats_retry_button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('journaling_stats_error_message')),
        findsNothing);
    expect(find.text('1,240'), findsOneWidget);
    expect(find.text('5 days'), findsOneWidget);
  });

  testWidgets(
      'same-range pull-to-refresh failure shows inline AMOLED danger banner and recovers on retry',
      (tester) async {
    var shouldFail = false;
    var words = 4820;
    final router = _FakeStatsRouter(
      onFetch: (range) async {
        if (shouldFail) return Error(Exception('refresh failed'));
        return Ok(_populatedSnapshot(
          range,
          streak: 4,
          activeDays: 14,
          inputs: 26,
          words: words,
          textInputs: 18,
          imageInputs: 5,
          audioInputs: 3,
          tags: const [UserStatsTopTag(label: 'journal', count: 11)],
        ));
      },
    );
    final vm = JournalingStatsViewModel(router: router, clock: () => fixedNow);

    await tester.pumpWidget(
      _buildTestApp(
        locale: const Locale('en'),
        child: JournalingStatsScreen(viewModel: vm),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4,820'), findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_refresh_error_banner')),
        findsNothing);

    // Pull to refresh and fail.
    shouldFail = true;
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    final bannerFinder =
        find.byKey(const ValueKey('journaling_stats_refresh_error_banner'));
    expect(bannerFinder, findsOneWidget);
    expect(find.byKey(const ValueKey('journaling_stats_error_message')),
        findsNothing);
    // Existing 30-day data remains visible beneath the inline banner.
    expect(find.text('4,820'), findsOneWidget);

    final bannerContainer = tester.widget<Container>(bannerFinder);
    final decoration = bannerContainer.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.dangerSurface);
    expect(
      (decoration.border! as Border).top.color,
      AppColors.dangerBorder,
    );

    // Tap Retry inside the inline banner to recover.
    shouldFail = false;
    words = 5100;
    await tester.tap(
        find.byKey(const ValueKey('journaling_stats_banner_retry_button')));
    await tester.pumpAndSettle();

    expect(bannerFinder, findsNothing);
    expect(find.text('5,100'), findsOneWidget);
  });

  testWidgets(
      'activity bar chart exposes localized semantic summary and excludes decorative bars',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      final router = _FakeStatsRouter(
        onFetch: (range) async => Ok(_populatedSnapshot(
          range,
          streak: 4,
          activeDays: 1,
          inputs: 26,
          words: 4820,
          textInputs: 26,
          imageInputs: 0,
          audioInputs: 0,
          tags: const [],
        )),
      );
      final vm =
          JournalingStatsViewModel(router: router, clock: () => fixedNow);

      await tester.pumpWidget(
        _buildTestApp(
          locale: const Locale('en'),
          child: JournalingStatsScreen(viewModel: vm),
        ),
      );
      await tester.pumpAndSettle();

      final chartFinder =
          find.byKey(const ValueKey('journaling_stats_activity_chart'));
      expect(chartFinder, findsOneWidget);

      final dailyNode = tester.getSemantics(chartFinder);
      expect(dailyNode.label, isNotEmpty);
      expect(dailyNode.label, contains('Oct 22'));
      expect(dailyNode.label, contains('Nov 20'));
      expect(dailyNode.label, contains('1 of 30 active days'));
      expect(dailyNode.label, contains('peak of 26 entries in a day'));
      expect(dailyNode.childrenCount, 0);

      // Switch to 90d weekly view and verify weekly summary semantics.
      await tester
          .tap(find.byKey(const ValueKey('journaling_stats_range_90d')));
      await tester.pumpAndSettle();

      final weeklyNode = tester.getSemantics(chartFinder);
      expect(weeklyNode.label, isNotEmpty);
      expect(weeklyNode.label, contains('Aug 23'));
      expect(weeklyNode.label, contains('Nov 20'));
      expect(weeklyNode.label, contains('1 of 13 active weeks'));
      expect(weeklyNode.label, contains('peak of 26 entries in a week'));
      expect(weeklyNode.childrenCount, 0);
    } finally {
      semantics.dispose();
    }
  });
}

UserStatsSnapshot _populatedSnapshot(
  UserStatsDateRange range, {
  required int streak,
  required int activeDays,
  required int inputs,
  required int words,
  required int textInputs,
  required int imageInputs,
  required int audioInputs,
  required List<UserStatsTopTag> tags,
}) {
  final daily = List.generate(range.dayCount, (index) {
    final date = range.start.add(Duration(days: index));
    final isLast = index == range.dayCount - 1;
    return UserStatsDailyPoint(
      date: date,
      inputs: isLast ? inputs : 0,
      words: isLast ? words : 0,
      cards: isLast ? inputs : 0,
      knowledgeUnits: 0,
      insights: 0,
      completedTodos: 0,
    );
  });
  return UserStatsSnapshot(
    range: range,
    summary: UserStatsSummary(
      totalInputs: inputs,
      totalWords: words,
      totalCards: inputs,
      totalKnowledgeUnits: 0,
      totalInsights: 0,
      totalCompletedTodos: 0,
      activeDays: activeDays,
      currentStreakDays: streak,
    ),
    daily: daily,
    sourceBreakdown: UserStatsSourceBreakdown(
      textInputs: textInputs,
      imageInputs: imageInputs,
      audioInputs: audioInputs,
    ),
    topTags: tags,
    dayDetails: const {},
  );
}

Widget _buildTestApp({
  required Locale locale,
  required Widget child,
  TextScaler? textScaler,
}) {
  return MaterialApp(
    theme: ThemeData.dark(useMaterial3: true),
    locale: locale,
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      ...AppLocalizations.localizationsDelegates,
      ...GlobalMaterialLocalizations.delegates,
    ],
    builder: (context, widget) {
      if (textScaler == null) return widget!;
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: textScaler),
        child: widget!,
      );
    },
    home: child,
  );
}

class _FakeStatsRouter implements MemexRouter {
  _FakeStatsRouter({required this.onFetch});

  final Future<Result<UserStatsSnapshot>> Function(UserStatsDateRange range)
      onFetch;

  @override
  Future<Result<UserStatsSnapshot>> fetchUserStatsSnapshot({
    required UserStatsDateRange range,
  }) =>
      onFetch(range);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
