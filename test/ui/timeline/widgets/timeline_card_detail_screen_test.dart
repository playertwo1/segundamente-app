import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/comment_settings_service.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/thread_document.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/timeline/widgets/timeline_card_detail_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Router extends Fake implements MemexRouter {
  @override
  void registerCardDetailForeground(String cardId) {}
  @override
  void unregisterCardDetailForeground(String cardId) {}
  @override
  Future<void> dismissCardDetailOnViewed(String cardId) async {}
  @override
  Future<String?> getUserAvatar() async => null;
  @override
  Future<CommentSettings> getCommentSettings() async => const CommentSettings();
  @override
  Future<Result<List<ThreadDocument>>> listThreadDocuments(String id) async =>
      const Ok([]);
  @override
  Future<Result<List<({String asset, int bytes})>>> largePdfsAwaiting(
    String cardId,
  ) async =>
      const Ok([]);
  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(TodoShortcutSettings.defaults);
  @override
  Future<Result<List<TodoItem>>> loadTodos({
    bool includeDeleted = false,
  }) async =>
      const Ok([]);
  @override
  Future<CardDetailModel> fetchCardDetail(String id) async => CardDetailModel(
        id: id,
        title: 'Caminhada no parque',
        timestamp: DateTime(2026, 5, 12, 7, 45),
        address: 'Parque do Lago',
        tags: const ['saúde'],
        rawContent: 'O sol ainda estava baixo.',
        insight:
            InsightData(text: '', relatedCards: const [], comments: const []),
        assets: const [],
      );
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting('pt');
  });

  Future<void> open(WidgetTester tester, {double scale = 1}) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('pt'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: TimelineCardDetailScreen(cardId: 'c1', router: _Router()),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('date, time and place come above the title', (tester) async {
    await open(tester);
    final when = find.textContaining('12 de maio de 2026 · 07:45');
    final title = find.text('Caminhada no parque');
    expect(when, findsOneWidget);
    expect(find.text('Parque do Lago'), findsOneWidget);
    expect(tester.getTopLeft(when).dy, lessThan(tester.getTopLeft(title).dy));
    // No comments: no empty heading.
    expect(find.text(UserStorage.l10n.entryConversation), findsNothing);
  });

  testWidgets('editing and deleting are in the menu', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('card_detail_more')));
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.entryEditTime), findsOneWidget);
    expect(find.text(UserStorage.l10n.entryEditPlace), findsOneWidget);
    await tester.tap(find.text(UserStorage.l10n.delete));
    await tester.pumpAndSettle();
    // Still asks before deleting.
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  testWidgets('fits a small screen at 200% text', (tester) async {
    await open(tester, scale: 2);
    expect(tester.takeException(), isNull);
  });
}
