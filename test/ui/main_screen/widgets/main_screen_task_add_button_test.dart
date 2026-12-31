import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/main.dart' show MainScreen, rootScaffoldMessengerKey;
import 'package:memex/ui/horizonte/view_models/inbox_viewmodel.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/knowledge/view_models/knowledge_base_viewmodel.dart';
import 'package:memex/ui/main_screen/widgets/ai_core_button.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:provider/provider.dart';
import 'package:share_handler/share_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeShareHandlerPlatform extends ShareHandlerPlatform {
  final StreamController<SharedMedia> controller =
      StreamController<SharedMedia>.broadcast();

  @override
  Future<SharedMedia?> getInitialSharedMedia() async => null;

  @override
  Future<void> resetInitialSharedMedia() async {}

  @override
  Stream<SharedMedia> get sharedMediaStream => controller.stream;

  Future<void> close() => controller.close();
}

class _StubTodoViewModel extends TodoViewModel {
  _StubTodoViewModel({required super.router})
      : super(autoSyncOnLoad: false, userIdResolver: () async => null);

  @override
  Future<void> load({bool showSpinner = true}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await AppDatabase.closeCurrent();
  });

  tearDown(() async {
    await AppDatabase.closeCurrent();
  });

  testWidgets(
    'on the tasks tab only the add-task button sits in the corner',
    (tester) async {
      final shareHandler = _FakeShareHandlerPlatform();
      ShareHandlerPlatform.instance = shareHandler;
      addTearDown(shareHandler.close);

      final router = MemexRouter();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<MemexRouter>.value(value: router),
            ChangeNotifierProvider<TimelineViewModel>(
              create: (_) => TimelineViewModel.forTest(autoLoad: false),
            ),
            ChangeNotifierProvider<InsightViewModel>(
              create: (_) => InsightViewModel(router: router),
            ),
            ChangeNotifierProvider<KnowledgeBaseViewModel>(
              create: (_) => KnowledgeBaseViewModel(router: router),
            ),
            ChangeNotifierProvider<TodoViewModel>(
              create: (_) => _StubTodoViewModel(router: router),
            ),
            ChangeNotifierProvider<InboxViewModel>(
              create: (_) => InboxViewModel(router: router),
            ),
            ChangeNotifierProvider<PersonaAvatarViewModel>(
              create: (_) => PersonaAvatarViewModel(router: router),
            ),
          ],
          child: MaterialApp(
            scaffoldMessengerKey: rootScaffoldMessengerKey,
            theme: AppTheme.amoledTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const MainScreen(),
          ),
        ),
      );

      final capture = find.byType(AICoreButton);
      expect(capture, findsOneWidget);
      final captureCenter = tester.getCenter(capture);

      // The capture button opens the choices, the chat among them.
      await tester.tap(capture);
      await tester.pump();
      // The button shrinks first, then the sheet comes in.
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const Key('horizonte_capture_talk')), findsOneWidget);
      final cancel = find.byKey(const Key('horizonte_capture_cancel'));
      await tester.ensureVisible(cancel);
      await tester.pump();
      await tester.tap(cancel);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(cancel, findsNothing);

      // Seen on the S25: the capture button covered the add-task button, so
      // every tap opened the chat and no task could be added from this tab.
      await tester.tap(find.byKey(const Key('horizonte_nav_tasks')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(capture, findsNothing);
      expect(find.byKey(const ValueKey('todo_add')), findsOneWidget);
      expect(
        tester.getCenter(find.byKey(const ValueKey('todo_add'))),
        captureCenter,
      );

      await tester.tap(find.byKey(const ValueKey('todo_add')));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byKey(const ValueKey('todo_quick_capture_sheet')),
          findsOneWidget);

      await tester.pump(const Duration(seconds: 6));
    },
  );
}
