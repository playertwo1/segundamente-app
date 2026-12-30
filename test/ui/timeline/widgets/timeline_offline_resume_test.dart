import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/timeline_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    EventBusService.instance.clearHandlers();
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await initializeDateFormatting('en');
  });

  tearDown(EventBusService.instance.clearHandlers);

  testWidgets(
      'tapping waiting_for_network badge in TimelineScreen resumes offline captures',
      (tester) async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final waitingCard = TimelineCardModel(
      id: 'offline-card-1',
      timestamp: DateTime(2026, 12, 14, 15, 0),
      tags: const [],
      status: 'waiting_for_network',
      uiConfigs: const [
        UiConfig(
          templateId: 'classic_card',
          data: {'content': 'Captured while offline'},
        ),
      ],
    );

    final timeline = TimelineViewModel.forTest(
      autoLoad: false,
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return Ok([waitingCard]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 1;
      },
    )
      ..hasMore = false
      ..addCard(waitingCard);

    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineScreen(
            viewModel: timeline,
            insightViewModel: insight,
            personaAvatarViewModel: persona,
          ),
        ),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();

    expect(resumeCalls, 1);
    expect(fetchCalls, 1);
  });

  testWidgets(
      'pulling to refresh in TimelineScreen resumes waiting_for_network captures',
      (tester) async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final waitingCard = TimelineCardModel(
      id: 'offline-card-2',
      timestamp: DateTime(2026, 12, 14, 15, 5),
      tags: const [],
      status: 'waiting_for_network',
      uiConfigs: const [
        UiConfig(
          templateId: 'classic_card',
          data: {'content': 'Pull to refresh offline capture'},
        ),
      ],
    );

    final timeline = TimelineViewModel.forTest(
      autoLoad: false,
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return Ok([waitingCard]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 1;
      },
    )
      ..hasMore = false
      ..addCard(waitingCard);

    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineScreen(
            viewModel: timeline,
            insightViewModel: insight,
            personaAvatarViewModel: persona,
          ),
        ),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    final refreshIndicator = tester.widget<RefreshIndicator>(
      find.byType(RefreshIndicator),
    );
    await refreshIndicator.onRefresh();
    await tester.pump();

    expect(resumeCalls, 1);
    expect(fetchCalls, 1);
  });

  testWidgets(
      'failed classic card in TimelineScreen keeps failure sheet behavior and does not call resumeOfflineCaptures',
      (tester) async {
    var resumeCalls = 0;
    const failureReason = 'Model request failed';
    final failedCard = TimelineCardModel(
      id: 'failed-card-1',
      timestamp: DateTime(2026, 12, 14, 15, 10),
      tags: const [],
      status: 'failed',
      failureReason: failureReason,
      uiConfigs: const [
        UiConfig(
          templateId: 'classic_card',
          data: {'content': 'Failed capture'},
        ),
      ],
    );

    final timeline = TimelineViewModel.forTest(
      autoLoad: false,
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 1;
      },
    )
      ..hasMore = false
      ..addCard(failedCard);

    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineScreen(
            viewModel: timeline,
            insightViewModel: insight,
            personaAvatarViewModel: persona,
          ),
        ),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    await tester.tap(find.text(UserStorage.l10n.failedStatus));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(failureReason), findsOneWidget);
    expect(resumeCalls, 0);
  });
}
