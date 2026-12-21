import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/config/app_flavor.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/chat/widgets/send_confirmation_view.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos.dart';
import 'package:memex/ui/horizonte/motion/horizonte_gestos_extra.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/motion/horizonte_palco_patterns.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_v3_06_conflict_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_v3_06_devices_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_v3_07_chat_widgets.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_v3_07_pc_bridge_widgets.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    AppFlavor.init('global');
    SharedPreferences.setMockInitialValues(<String, Object>{'language': 'pt'});
    await UserStorage.initL10n();
  });

  group('V3-06 · Vínculo confiável', () {
    testWidgets('06-01 conflict sheet compares versions and supports recompare',
        (tester) async {
      var keptLocal = 0;
      var keptRemote = 0;
      var recompared = 0;

      await tester.pumpWidget(
        _wrap(
          HorizonteConflictReviewSheet(
            title: 'Duas edições da pauta',
            localVersion: 'Celular • 09:30',
            remoteVersion: 'Notebook • 10:00',
            outdated: true,
            onKeepLocal: () => keptLocal++,
            onKeepRemote: () => keptRemote++,
            onRecompare: () => recompared++,
          ),
          disableAnimations: true,
        ),
      );

      expect(find.byType(BeforeAfterSplit), findsOneWidget);
      expect(find.text('Duas edições da pauta'), findsOneWidget);
      expect(find.text('Celular • 09:30'), findsOneWidget);
      expect(find.text('Notebook • 10:00'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v3_06_conflict_recompare')));
      await tester.tap(find.byKey(const ValueKey('v3_06_conflict_keep_local')));
      await tester.tap(find.byKey(const ValueKey('v3_06_conflict_keep_remote')));
      await tester.pump();

      expect(recompared, 1);
      expect(keptLocal, 1);
      expect(keptRemote, 1);
    });

    testWidgets('06-02 authorized device card shows factual queue and reconnect',
        (tester) async {
      var reviewed = 0;
      var reconnected = 0;

      await tester.pumpWidget(
        _wrap(
          HorizonteAuthorizedDeviceCard(
            deviceName: 'Notebook autorizado',
            lastExchangeLabel: 'Última troca • 09:14',
            pendingChanges: 2,
            bridgeState: TraversalState.queued,
            isOffline: true,
            onReviewAccess: () => reviewed++,
            onReconnect: () => reconnected++,
          ),
        ),
      );

      expect(find.text('2 alterações na fila'), findsOneWidget);
      expect(find.byType(TraversalBridge), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v3_06_device_reconnect')));
      expect(reconnected, 1);
      expect(reviewed, 0);
    });

    testWidgets('06-03 confirm pairing displays code and D-088/089 scope note',
        (tester) async {
      var confirmed = 0;
      var cancelled = 0;

      await tester.pumpWidget(
        _wrap(
          HorizonteConfirmPairingSheet(
            deviceName: 'Notebook da sala',
            verificationCode: '482 915',
            expiryLabel: 'Expira em 1 min',
            onConfirm: () => confirmed++,
            onCancel: () => cancelled++,
          ),
        ),
      );

      expect(find.text('482 915'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('v3_06_pairing_scope_note')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('v3_06_pairing_cancel')));
      await tester.tap(find.byKey(const ValueKey('v3_06_pairing_confirm')));
      expect(cancelled, 1);
      expect(confirmed, 1);
    });
  });

  group('V3-07 · Conversas, PC, voz e missão', () {
    testWidgets('07-01 PC history card is strictly read-only', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        _wrap(
          HorizontePcHistoryCard(
            title: 'Conversa arquivada',
            summary: 'Resumo de ontem',
            onViewMessages: () => opened++,
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey('v3_07_pc_history_readonly')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('v3_07_pc_history_open')));
      expect(opened, 1);
    });

    testWidgets('07-02 PC live session supports interrupt and offline history',
        (tester) async {
      var interrupted = 0;
      var historyOpened = 0;

      await tester.pumpWidget(
        _wrap(
          HorizontePcLiveSessionCard(
            deviceName: 'Notebook',
            promptPreview: 'Organize as ideias',
            statusText: 'Preparando resposta…',
            bridgeState: TraversalState.sending,
            isStreaming: true,
            onInterrupt: () => interrupted++,
            onOpenHistory: () => historyOpened++,
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('v3_07_pc_live_interrupt')));
      expect(interrupted, 1);

      await tester.pumpWidget(
        _wrap(
          HorizontePcLiveSessionCard(
            deviceName: 'Notebook',
            promptPreview: 'Organize as ideias',
            statusText: 'Conexão perdida',
            bridgeState: TraversalState.failed,
            isStreaming: false,
            disconnected: true,
            onInterrupt: () => interrupted++,
            onOpenHistory: () => historyOpened++,
          ),
        ),
      );

      await tester.tap(find.byKey(const ValueKey('v3_07_pc_live_history')));
      expect(historyOpened, 1);
    });

    testWidgets('07-03 mission tracker separates receipt, accepted, result',
        (tester) async {
      var cancelled = 0;
      await tester.pumpWidget(
        _wrap(
          HorizonteMissionTrackerCard(
            title: 'Preparar resumo',
            statusLabel: 'Aguardando o notebook',
            expiryLabel: 'Expira hoje às 18h',
            activeStageIndex: 1,
            onRequestCancel: () => cancelled++,
          ),
        ),
      );

      expect(find.byType(EventTrailIndicator), findsOneWidget);
      expect(find.text('Recibo'), findsOneWidget);
      expect(find.text('Aceite'), findsOneWidget);
      expect(find.text('Resultado'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('v3_07_mission_cancel')));
      expect(cancelled, 1);
    });

    testWidgets('07-04 mission result card displays sources and honors reduced motion',
        (tester) async {
      var reviewed = 0;
      await tester.pumpWidget(
        _wrap(
          HorizonteMissionResultCard(
            title: 'Resumo disponível',
            statusLabel: 'Notebook • Concluída',
            sourceCount: 2,
            visible: true,
            onReviewResult: () => reviewed++,
          ),
          disableAnimations: true,
        ),
      );

      expect(find.text('2 fontes compartilhadas'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('v3_07_mission_review_result')));
      expect(reviewed, 1);
    });

    testWidgets('07-05 local task review uses InkCheckmark with confirm and undo',
        (tester) async {
      var confirmed = 0;
      var undone = 0;

      await tester.pumpWidget(
        _wrap(
          HorizonteLocalTaskReviewCard(
            taskTitle: 'Revisar pauta amanhã',
            originLabel: 'Origem • Conversa no PC',
            confirmed: false,
            onConfirm: () => confirmed++,
            onUndo: () => undone++,
          ),
          disableAnimations: true,
        ),
      );

      expect(find.byType(InkCheckmark), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('v3_07_review_confirm')));
      expect(confirmed, 1);

      await tester.pumpWidget(
        _wrap(
          HorizonteLocalTaskReviewCard(
            taskTitle: 'Revisar pauta amanhã',
            originLabel: 'Origem • Conversa no PC',
            confirmed: true,
            onConfirm: () => confirmed++,
            onUndo: () => undone++,
          ),
          disableAnimations: true,
        ),
      );

      await tester.tap(find.byKey(const ValueKey('v3_07_review_undo')));
      expect(undone, 1);
    });

    testWidgets('07-06/09 engine banner shows new messages without forced scroll',
        (tester) async {
      var jumped = 0;
      await tester.pumpWidget(
        _wrap(
          HorizonteChatEngineBanner(
            engineLabel: 'Lumen no celular',
            hasNewMessages: true,
            onJumpToLatest: () => jumped++,
          ),
          disableAnimations: true,
        ),
      );

      expect(find.text('Lumen no celular'), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('v3_07_new_messages_button')));
      expect(jumped, 1);
    });

    testWidgets('07-10 assistant mode selector switches mode cleanly',
        (tester) async {
      HorizonteAssistantMode selected = HorizonteAssistantMode.quickQueryReadOnly;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) => _wrap(
            HorizonteAssistantModeSelector(
              selectedMode: selected,
              onSelect: (mode) => setState(() => selected = mode),
            ),
            disableAnimations: true,
          ),
        ),
      );

      await tester
          .tap(find.byKey(const ValueKey('v3_07_mode_assistant_review')));
      await tester.pump();
      expect(selected, HorizonteAssistantMode.assistantWithReview);
    });

    testWidgets('07-11 SendConfirmationView toggles PrivacyCurtain preview',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 520,
              child: SendConfirmationView(
                outgoingText: 'Trecho confidencial de teste',
                timestampsFound: true,
                pdfUnsupported: false,
                onConfirm: () {},
                onCancel: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(PrivacyCurtain), findsOneWidget);
      await tester
          .tap(find.byKey(const ValueKey('send_privacy_curtain_toggle')));
      await tester.pumpAndSettle();

      final curtain = tester.widget<PrivacyCurtain>(find.byType(PrivacyCurtain));
      expect(curtain.obscured, isTrue);
    });
  });
}
