import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/engine_run_recorder.dart';
import 'package:memex/domain/models/engine_run.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/horizonte/widgets/constellation_links.dart';
import 'package:memex/ui/horizonte/widgets/event_trail_indicator.dart';
import 'package:memex/ui/horizonte/widgets/inbox_tab_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          disableAnimations: disableAnimations,
        ),
        child: child,
      ),
    );
  }

  testWidgets(
      'InboxTabScreen observes EngineRunRecorder and supports undo dismiss',
      (tester) async {
    final recorder = EngineRunRecorder();
    addTearDown(recorder.dispose);

    await tester.pumpWidget(
      wrap(InboxTabScreen(runRecorder: recorder)),
    );
    await tester.tap(find.byKey(const Key('horizonte_inbox_filter_unread')));
    await tester.pump();
    expect(
        find.text(UserStorage.l10n.horizonteInboxEmptyUnread), findsOneWidget);

    recorder.record(
      EngineRun(
        runId: 'run-1',
        profileId: 'p1',
        source: 'Resumo semanal',
        executor: 'local',
        status: EngineRunStatus.succeeded,
        stage: EngineRunStage.saved,
        updatedAt: DateTime.utc(2026, 5, 12, 9, 4),
        sourceRefs: const ['Nota A', 'Tarefa B'],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Resumo semanal'), findsWidgets);
    expect(
      find.textContaining('leitura não confirmada'),
      findsOneWidget,
    );
    expect(find.byType(EventTrailIndicator), findsOneWidget);
    expect(find.byType(ConstellationLinks), findsOneWidget);

    // Correspondência: dismiss via button (no swipe required) and undo.
    await tester.tap(
      find.byKey(const ValueKey('horizonte_inbox_dismiss_engine_run_run-1')),
    );
    await tester.pumpAndSettle();
    expect(
        find.byKey(const Key('horizonte_inbox_undo_banner')), findsOneWidget);
    expect(find.byType(EventTrailIndicator), findsNothing);

    await tester.tap(find.byKey(const Key('horizonte_inbox_undo_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('horizonte_inbox_undo_banner')), findsNothing);
    expect(find.byType(EventTrailIndicator), findsOneWidget);
  });

  testWidgets(
      'InboxTabScreen routes persona and pc runs and honors reduced motion',
      (tester) async {
    final recorder = EngineRunRecorder();
    addTearDown(recorder.dispose);
    recorder.record(
      EngineRun(
        runId: 'p-1',
        profileId: 'p1',
        source: 'persona_daily',
        executor: 'persona',
        status: EngineRunStatus.skipped,
        stage: EngineRunStage.blocked,
        updatedAt: DateTime.utc(2026, 5, 12, 9, 10),
      ),
    );
    recorder.record(
      EngineRun(
        runId: 'pc-1',
        profileId: 'p1',
        source: 'lumen_sync',
        executor: 'lumen',
        status: EngineRunStatus.running,
        stage: EngineRunStage.attempted,
        updatedAt: DateTime.utc(2026, 5, 12, 9, 12),
      ),
    );

    await tester.pumpWidget(
      wrap(InboxTabScreen(runRecorder: recorder), disableAnimations: true),
    );
    await tester.tap(find.byKey(const Key('horizonte_inbox_filter_unread')));
    await tester.pump();
    expect(find.text('persona_daily'), findsNothing);
    expect(find.text('lumen_sync'), findsNothing);

    await tester.tap(find.byKey(const Key('horizonte_inbox_filter_personas')));
    await tester.pump();
    expect(find.text('persona_daily'), findsOneWidget);
    expect(find.textContaining('Canal bloqueado'), findsOneWidget);

    await tester.tap(find.byKey(const Key('horizonte_inbox_filter_pc')));
    await tester.pump();
    expect(find.text('lumen_sync'), findsOneWidget);
    expect(find.textContaining('Em andamento'), findsOneWidget);
  });

  testWidgets('shows who sent it and lets an item be answered in place',
      (tester) async {
    var answered = false;
    var opened = false;
    await tester.pumpWidget(
      wrap(
        InboxTabScreen(
          items: [
            HorizonteInboxItem(
              id: 'q',
              title: '',
              subtitle: 'Uma pergunta da IA',
              category: InboxFilter.unread,
              content: TextButton(
                onPressed: () => answered = true,
                child: const Text('Sim'),
              ),
            ),
            HorizonteInboxItem(
              id: 'p',
              title: 'Mentora',
              subtitle: 'Como foi a manhã?',
              category: InboxFilter.personas,
              time: '09:29',
              dismissible: false,
              onTap: () => opened = true,
            ),
          ],
        ),
      ),
    );
    expect(find.text(UserStorage.l10n.inboxWaiting(2)), findsOneWidget);
    expect(find.text('Uma pergunta da IA'), findsOneWidget);
    await tester.tap(find.text('Sim'));
    expect(answered, isTrue);
    expect(find.text('09:29'), findsOneWidget);
    // Reading the conversation is what takes it out of the list.
    expect(
        find.byKey(const ValueKey('horizonte_inbox_dismiss_p')), findsNothing);
    await tester.tap(find.text('Mentora'));
    expect(opened, isTrue);
  });
}
