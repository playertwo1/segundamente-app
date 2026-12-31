import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/domain/models/insight_detail_model.dart';
import 'package:memex/domain/models/insight_trigger.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/widgets/event_trail_indicator.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/insight/widgets/insight_detail_page.dart';
import 'package:memex/ui/insight/widgets/insight_screen.dart';
import 'package:memex/ui/insight/widgets/insight_template_gallery_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    EventBusService.instance.clearHandlers();
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  tearDown(() {
    EventBusService.instance.clearHandlers();
  });

  testWidgets(
      'InsightScreen distinguishes no sample, no model, stale, error and trail',
      (tester) async {
    final recorder = EngineRunRecorder()
      ..record(
        EngineRun(
          runId: 'ins-1',
          profileId: 'p1',
          source: 'insights',
          executor: 'local',
          status: EngineRunStatus.succeeded,
          stage: EngineRunStage.saved,
          updatedAt: DateTime.utc(2026, 5, 12, 9, 0),
        ),
      );
    addTearDown(recorder.dispose);

    final vm = InsightViewModel(router: MemexRouter())
      ..isLoading = false
      ..insights = [];
    addTearDown(vm.dispose);

    Widget wrap() => MaterialApp(
          locale: const Locale('pt'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: InsightScreen(
              viewModel: vm,
              isEmbedded: true,
              runRecorder: recorder,
            ),
          ),
        );

    vm.lastRun = InsightRunStatus(
      outcome: InsightOutcome.tooFewRecords,
      detail: '2',
      at: DateTime.now(),
    );
    await tester.pumpWidget(wrap());
    expect(
        find.byKey(const ValueKey('insight_state_no_sample')), findsOneWidget);
    expect(
        find.byKey(const ValueKey('insight_engine_run_trail')), findsOneWidget);

    vm.lastRun = InsightRunStatus(
      outcome: InsightOutcome.noModel,
      at: DateTime.now(),
    );
    vm.notifyListeners();
    await tester.pump();
    expect(
        find.byKey(const ValueKey('insight_state_no_model')), findsOneWidget);

    vm.lastRun = InsightRunStatus(
      outcome: InsightOutcome.saved,
      at: DateTime.now().subtract(const Duration(days: 10)),
    );
    vm.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('insight_state_stale')), findsOneWidget);

    vm.lastRun = InsightRunStatus(
      failed: true,
      at: DateTime.now(),
    );
    vm.notifyListeners();
    await tester.pump();
    expect(find.byKey(const ValueKey('insight_state_error')), findsOneWidget);
  });

  testWidgets(
      'InsightDetailPage shows its records as rows and EventTrailIndicator',
      (tester) async {
    final recorder = EngineRunRecorder()
      ..record(
        EngineRun(
          runId: 'ins-detail',
          profileId: 'p1',
          source: 'i-1',
          executor: 'local',
          status: EngineRunStatus.succeeded,
          stage: EngineRunStage.saved,
          updatedAt: DateTime.utc(2026, 5, 12, 9, 0),
        ),
      );
    addTearDown(recorder.dispose);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: InsightDetailPage(
          id: 'i-1',
          runRecorder: recorder,
          detailLoader: (_) async => InsightDetailModel(
            insight: InsightMetadataModel(
              id: 'i-1',
              title: 'Manhãs livres',
              icon: '',
              type: 'default',
            ),
            content: 'Resumo da semana.',
            analysis: '',
            relatedCards: [
              RelatedCardModel(
                id: 'c-1',
                title: 'Caminhada no parque',
                createdAt: 0,
                tags: const [],
                uiConfigs: const [],
                status: 'completed',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(EventTrailIndicator), findsOneWidget);
    expect(
      find.widgetWithText(EditorialRow, 'Caminhada no parque'),
      findsOneWidget,
    );
  });

  testWidgets('InsightTemplateGalleryPage renders preview scope banner',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('pt'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: InsightTemplateGalleryPage(),
      ),
    );
    await tester.pump();
    expect(
      find.byKey(const ValueKey('insight_template_scope_banner')),
      findsOneWidget,
    );
  });
}
