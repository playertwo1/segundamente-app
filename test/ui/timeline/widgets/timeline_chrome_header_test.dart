import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/ui/character/view_models/persona_avatar_viewmodel.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/character_avatar.dart';
import 'package:memex/ui/core/widgets/memex_brand_title.dart';
import 'package:memex/ui/insight/view_models/insight_viewmodel.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/ui/timeline/widgets/timeline_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    EventBusService.instance.clearHandlers();
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  tearDown(EventBusService.instance.clearHandlers);

  testWidgets('chrome header stays mounted when the timeline list notifies',
      (tester) async {
    final timeline = TimelineViewModel.forTest(autoLoad: false);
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

    expect(find.byType(MemexBrandTitle), findsOneWidget);
    expect(find.byTooltip('Search'), findsOneWidget);
    final userAvatar = tester.widget<CharacterAvatar>(
      find.byWidgetPredicate(
        (widget) => widget is CharacterAvatar && widget.size == 32,
      ),
    );
    expect(userAvatar.backgroundColor, AppColors.textPrimary);
    timeline.notifyListeners();
    await tester.pump();
    expect(find.byType(MemexBrandTitle), findsOneWidget);
  });

  testWidgets('header menu calls its callback and there is no chat row',
      (tester) async {
    final timeline = TimelineViewModel.forTest(autoLoad: false);
    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);
    var menuTaps = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineScreen(
            viewModel: timeline,
            insightViewModel: insight,
            personaAvatarViewModel: persona,
            onMenuTap: () => menuTaps++,
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip(UserStorage.l10n.navMenu));
    await tester.pump();

    expect(menuTaps, 1);
    // The chat row is gone: the + button and the menu already open the chat.
    expect(find.text(UserStorage.l10n.chatWithSegundaMente), findsNothing);
  });

  testWidgets('profile avatar is a labelled button with a 48dp touch target',
      (tester) async {
    final timeline = TimelineViewModel.forTest(autoLoad: false);
    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);
    final handle = tester.ensureSemantics();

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

    final label = find.bySemanticsLabel(UserStorage.l10n.navProfile);
    expect(label, findsOneWidget);
    expect(
      tester.getSemantics(label),
      isSemantics(isButton: true, hasTapAction: true),
    );
    final target = find.ancestor(
      of: find.byWidgetPredicate(
        (widget) => widget is CharacterAvatar && widget.size == 32,
      ),
      matching: find.byType(SizedBox),
    );
    expect(
      target.evaluate().any((e) {
        final size = tester.getSize(find.byWidget(e.widget));
        return size.width >= 48 && size.height >= 48;
      }),
      isTrue,
    );
    handle.dispose();
  });

  testWidgets('swiping between two filtered lists keeps their scroll apart',
      (tester) async {
    final timeline = TimelineViewModel.forTest(
      fetchTags: () async => Ok([
        TagModel(name: 'um', icon: '1', iconType: TagIconType.emoji),
        TagModel(name: 'dois', icon: '2', iconType: TagIconType.emoji),
      ]),
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async =>
          Ok([
        for (var i = 0; i < 12; i++)
          TimelineCardModel(
            id: '2026/12/24.md#ts_$i',
            timestamp: DateTime(2026, 12, 24, 8, i),
            tags: const ['um', 'dois'],
            status: 'completed',
            title: 'Registro $i',
            uiConfigs: const [],
          ),
      ]),
    );
    final insight = InsightViewModel(router: MemexRouter());
    final persona = PersonaAvatarViewModel(router: MemexRouter());
    addTearDown(timeline.dispose);
    addTearDown(insight.dispose);
    addTearDown(persona.dispose);
    await initializeDateFormatting('en');
    await timeline.fetchTags();
    await timeline.loadCards(refresh: true);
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
    await tester.pump(const Duration(milliseconds: 100));
    final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
    pages.jumpToPage(2);
    await tester.pump(const Duration(milliseconds: 100));

    // Halfway through the swipe both lists are on screen.
    pages.jumpTo(pages.position.viewportDimension * 2.5);
    await tester.pump(const Duration(milliseconds: 100));

    final controllers = tester
        .widgetList<ListView>(find.byWidgetPredicate((widget) =>
            widget is ListView &&
            widget.scrollDirection == Axis.vertical &&
            widget.controller != null))
        .map((list) => list.controller)
        .toList();
    expect(controllers, hasLength(2));
    expect(controllers.toSet(), hasLength(2));
    expect(tester.takeException(), isNull);
  });
}
