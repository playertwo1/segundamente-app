import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/ui/chat/view_models/voice_dictation_viewmodel.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_activity_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_capture_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_landscape_banner.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_shortcuts_sheet.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_voice_capture_sheet.dart';
import 'package:memex/ui/horizonte/widgets/today_tab_screen.dart';
import 'package:memex/ui/main_screen/widgets/main_menu_drawer.dart';
import 'package:memex/ui/main_screen/widgets/radial_menu.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('pt');
    await initializeDateFormatting('en');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  Widget wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

  group('HorizonteActivitySheet (01-02)', () {
    testWidgets('shows idle state with no fake progress', (tester) async {
      await tester.pumpWidget(wrap(const HorizonteActivitySheet()));
      final l10n = UserStorage.l10n;
      expect(find.text(l10n.horizonteActivityTitle), findsOneWidget);
      expect(find.text(l10n.horizonteActivityIdleTitle), findsOneWidget);
      expect(find.text(l10n.horizonteActivityIdleSubtitle), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });

    testWidgets('shows paused recovery state and invokes onResume', (
      tester,
    ) async {
      var resumed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showHorizonteActivitySheet(
                  context: context,
                  isPaused: true,
                  onResume: () => resumed = true,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.horizonteActivityPausedTitle), findsOneWidget);
      expect(find.text(l10n.horizonteActivityResume), findsOneWidget);

      await tester
          .tap(find.byKey(const Key('horizonte_activity_resume_button')));
      await tester.pumpAndSettle();
      expect(resumed, isTrue);
    });

    testWidgets('shows pause and stop controls when active audio supports them',
        (tester) async {
      var paused = false;
      var stopped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showHorizonteActivitySheet(
                  context: context,
                  isActive: true,
                  activityTitle: 'Gravando',
                  onPause: () => paused = true,
                  onStop: () => stopped = true,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('%'), findsNothing);
      await tester
          .tap(find.byKey(const Key('horizonte_activity_pause_button')));
      await tester.pumpAndSettle();
      expect(paused, isTrue);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('horizonte_activity_stop_button')));
      await tester.pumpAndSettle();
      expect(stopped, isTrue);
    });

    testWidgets(
        'renders LinearProgressIndicator for batch progress and VoiceWaveformBar only for real audio samples',
        (tester) async {
      // 1. Batch progress -> LinearProgressIndicator, no VoiceWaveformBar, no Pause
      await tester.pumpWidget(
        wrap(
          const HorizonteActivitySheet(
            isActive: true,
            activityTitle: 'Sincronizando',
            progress: 0.5,
          ),
        ),
      );

      expect(
        find.byKey(const Key('horizonte_activity_linear_progress')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('horizonte_activity_audio_wave')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('horizonte_activity_pause_button')),
        findsNothing,
      );

      // 2. Real audio samples -> VoiceWaveformBar, no LinearProgressIndicator
      await tester.pumpWidget(
        wrap(
          const HorizonteActivitySheet(
            isActive: true,
            activityTitle: 'Gravando',
            audioSamples: [0.2, 0.6, 0.4, 0.8],
            audioProgress: 1.0,
          ),
        ),
      );

      expect(
        find.byKey(const Key('horizonte_activity_audio_wave')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('horizonte_activity_linear_progress')),
        findsNothing,
      );
    });
  });

  group('HorizonteCaptureSheet (01-03)', () {
    testWidgets('returns selected capture intent', (tester) async {
      HorizonteCaptureAction? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showHorizonteCaptureSheet(context: context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.horizonteCaptureTitle), findsOneWidget);
      expect(find.text(l10n.horizonteCaptureWriteNote), findsOneWidget);
      expect(find.text(l10n.horizonteCaptureRecordAudio), findsOneWidget);
      expect(find.text(l10n.horizonteCaptureCreateTask), findsOneWidget);
      expect(find.text(l10n.horizonteShortcutsListTitle), findsOneWidget);

      await tester.tap(find.byKey(const Key('horizonte_capture_create_task')));
      await tester.pumpAndSettle();
      expect(result, HorizonteCaptureAction.createTask);

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const Key('horizonte_capture_open_shortcuts')));
      await tester.pumpAndSettle();
      expect(result, HorizonteCaptureAction.openShortcuts);
    });

    testWidgets('every choice can be reached on a small screen with large text',
        (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      HorizonteCaptureAction? result;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: 2,
            maxScaleFactor: 2,
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showHorizonteCaptureSheet(context: context);
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final talk = find.byKey(const Key('horizonte_capture_talk'));
      await tester.ensureVisible(talk);
      await tester.pumpAndSettle();
      await tester.tap(talk);
      await tester.pumpAndSettle();
      expect(result, HorizonteCaptureAction.talk);
    });
  });

  group('HorizonteVoiceCaptureSheet (01-03 / 01-10)', () {
    testWidgets(
      'records real audio, transcribes into editable review without auto-send',
      (tester) async {
        final controller = StreamController<Uint8List>();
        addTearDown(controller.close);
        final vm = VoiceDictationViewModel(
          requestPermission: () async => true,
          startStream: () async => controller.stream,
          stopStream: () async {},
          transcribe: (_) async => 'texto transcrito',
        );
        addTearDown(vm.dispose);
        String? reviewed;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    reviewed = await showHorizonteVoiceCaptureSheet(
                      context: context,
                      voiceViewModel: vm,
                      requiresModelDownload: () async => false,
                    );
                  },
                  child: const Text('record'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('record'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('horizonte_voice_stop_button')),
            findsOneWidget);
        controller.add(Uint8List(320));
        await tester.tap(find.byKey(const Key('horizonte_voice_stop_button')));
        await tester.pumpAndSettle();

        // Must stay in review phase and NOT auto-return/send.
        expect(reviewed, isNull);
        expect(find.byKey(const Key('horizonte_voice_review_field')),
            findsOneWidget);
        expect(find.text('texto transcrito'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('horizonte_voice_review_field')),
          'texto revisado',
        );
        await tester
            .tap(find.byKey(const Key('horizonte_voice_continue_button')));
        await tester.pumpAndSettle();
        expect(reviewed, 'texto revisado');
      },
    );
  });

  group('TodayTabScreen V3-01 wiring (01-01)', () {
    testWidgets(
      'shows latest journal entry, opens orbit and capture, toggles last-light slider',
      (tester) async {
        final calls = <String>[];
        await tester.pumpWidget(
          wrap(
            TodayTabScreen(
              now: DateTime(2026, 5, 12, 9, 30),
              tasks: const [
                TodayTask(title: 'Revisar a pauta', meta: '10:30', hour: 10.5),
              ],
              entries: [
                TodayEntry(
                  title: 'Caminhada no parque',
                  meta: 'Diário',
                  onOpen: (_) => calls.add('latest'),
                ),
              ],
              onOpenJournal: () => calls.add('journal'),
              onOpenTasks: () => calls.add('tasks'),
              onOpenCalendar: () => calls.add('calendar'),
              onOrbitTap: () => calls.add('orbit'),
              onOpenChat: () => calls.add('chat'),
            ),
          ),
        );

        expect(find.text('Revisar a pauta'), findsOneWidget);
        expect(find.text('Caminhada no parque'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Horizonte'));
        final journal =
            find.byKey(const Key('horizonte_today_shortcut_journal'));
        await tester.scrollUntilVisible(journal, 120);
        await tester.ensureVisible(journal);
        await tester.tap(journal);
        final chat = find.byKey(const Key('horizonte_today_chat'));
        await tester.scrollUntilVisible(chat, 120);
        await tester.ensureVisible(chat);
        await tester.tap(chat);
        await tester.pump();
        expect(calls, ['orbit', 'latest', 'chat']);
        await tester.drag(find.byType(ListView), const Offset(0, 2000));
        await tester.pumpAndSettle();

        // Toggle interactive daylight explorer without changing device clock.
        expect(
            find.byKey(const Key('horizonte_last_light_slider')), findsNothing);
        final banner = find.byKey(const Key('horizonte_last_light_banner'));
        await tester.ensureVisible(banner);
        await tester.tap(banner);
        await tester.pump();
        expect(find.byKey(const Key('horizonte_last_light_slider')),
            findsOneWidget);
        expect(find.text('09:30'), findsOneWidget);
        await tester.tap(find.byKey(const Key('horizonte_last_light_close')));
        await tester.pump();
        expect(
            find.byKey(const Key('horizonte_last_light_slider')), findsNothing);

        // Toggle EclipseFocusView and restore on exit.
        final focusToggle =
            find.byKey(const Key('horizonte_today_focus_toggle'));
        await tester.ensureVisible(focusToggle);
        await tester.tap(focusToggle);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('eclipse_exit_focus_button')),
          findsOneWidget,
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('eclipse_exit_focus_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('eclipse_exit_focus_button')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'HorizonteLandscapeBanner keeps last-light slider working under disableAnimations',
      (tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: wrap(
              TodayTabScreen(
                now: DateTime(2026, 5, 12, 9, 30),
                tasks: const [
                  TodayTask(
                    title: 'Revisar a pauta',
                    meta: '10:30',
                    hour: 10.5,
                  ),
                ],
                onOpenJournal: () {},
                onOpenTasks: () {},
                onOpenCalendar: () {},
                onOrbitTap: () {},
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('horizonte_last_light_banner')));
        await tester.pump();

        final sliderFinder =
            find.byKey(const Key('horizonte_last_light_slider'));
        expect(sliderFinder, findsOneWidget);
        expect(find.text('09:30'), findsOneWidget);

        // Move slider to 17:30 (warm golden hour) and verify immediate update.
        final slider = tester.widget<Slider>(sliderFinder);
        slider.onChanged!(17.5);
        await tester.pump();
        expect(find.text('17:30'), findsOneWidget);
      },
    );

    testWidgets(
      'HorizonteLandscapeBanner live-clock mode disposes timer cleanly',
      (tester) async {
        await tester.pumpWidget(
          wrap(const HorizonteLandscapeBanner(height: 168)),
        );
        await tester.pump(const Duration(seconds: 2));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets('shows overdue count badge distinctly when overdueCount > 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          TodayTabScreen(
            now: DateTime(2026, 5, 12, 9, 30),
            tasks: const [TodayTask(title: 'Revisar a pauta')],
            overdueCount: 2,
            onOpenJournal: () {},
            onOpenTasks: () {},
            onOpenCalendar: () {},
          ),
        ),
      );

      expect(find.byKey(const Key('horizonte_today_overdue_count')),
          findsOneWidget);
      expect(
        find.text(UserStorage.l10n.todayOverdue(2)),
        findsOneWidget,
      );
    });
  });

  group('HorizonteShortcutsSheet & RadialMenu (01-10)', () {
    testWidgets('exposes quick actions in list sheet even when shortcuts empty',
        (tester) async {
      HorizonteShortcutSelection? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  selected = await showHorizonteShortcutsSheet(
                    context: context,
                    items: const [],
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('horizonte_shortcut_quick_task')));
      await tester.pumpAndSettle();
      expect(selected, isA<QuickTaskSelection>());
    });

    testWidgets(
        'RadialMenu renders accessible list button and honors reduced motion',
        (tester) async {
      var listOpened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(400, 800),
              disableAnimations: true,
            ),
            child: Scaffold(
              body: Stack(
                children: [
                  RadialMenu(
                    items: const [],
                    center: const Offset(200, 500),
                    visible: true,
                    onItemSelected: (_) {},
                    onCancel: () {},
                    onViewAsList: () => listOpened = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('radial_menu_view_as_list')));
      await tester.pump();
      expect(listOpened, isTrue);
    });
  });

  group('MainMenuDrawer V3-01 groups (01-08)', () {
    testWidgets('shows Biblioteca, Inteligência and Conta headers', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MainMenuDrawer(
              currentTab: 0,
              onSelectTab: (_) {},
              onOpenChat: () {},
              onOpenChatHistory: () {},
              onOpenTodo: () {},
              onOpenCalendar: () {},
              onOpenTags: () {},
              onOpenTopics: () {},
              onOpenSavedViews: () {},
              onOpenGlossary: () {},
              onOpenMemory: () {},
              onOpenMediaLibrary: () {},
              onOpenActivity: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      );

      final l10n = UserStorage.l10n;
      expect(find.text(l10n.horizonteDrawerGroupLibrary), findsOneWidget);
      expect(find.text(l10n.horizonteDrawerGroupIntelligence), findsOneWidget);
      expect(find.text(l10n.horizonteDrawerGroupAccount), findsOneWidget);
    });

    testWidgets(
        'marks Todo selected when isTodoSelected is true without highlighting Knowledge',
        (tester) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MainMenuDrawer(
              currentTab: -1,
              isTodoSelected: true,
              onSelectTab: (_) {},
              onOpenChat: () {},
              onOpenChatHistory: () {},
              onOpenTodo: () {},
              onOpenCalendar: () {},
              onOpenTags: () {},
              onOpenTopics: () {},
              onOpenSavedViews: () {},
              onOpenGlossary: () {},
              onOpenMemory: () {},
              onOpenMediaLibrary: () {},
              onOpenActivity: () {},
              onOpenProfile: () {},
            ),
          ),
        ),
      );

      final l10n = UserStorage.l10n;
      final todoTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text(l10n.todoTitle),
          matching: find.byType(ListTile),
        ),
      );
      final knowledgeTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text(l10n.navKnowledge),
          matching: find.byType(ListTile),
        ),
      );
      final timelineTile = tester.widget<ListTile>(
        find.ancestor(
          of: find.text(l10n.navTimeline),
          matching: find.byType(ListTile),
        ),
      );
      expect(todoTile.selected, isTrue);
      expect(knowledgeTile.selected, isFalse);
      expect(timelineTile.selected, isFalse);
    });
  });
}
