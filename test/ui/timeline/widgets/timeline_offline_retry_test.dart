import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/core/cards/native_card_factory.dart';
import 'package:memex/ui/core/cards/templates/classic_card.dart';
import 'package:memex/ui/timeline/widgets/timeline_screen.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting('pt');
  });

  testWidgets(
      'waiting_for_network ClassicCard badge triggers onRetryTap with refresh cue and semantics',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      var retryTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ClassicCard(
              data: const {
                'content': 'Captura offline',
                'status': 'waiting_for_network',
              },
              onRetryTap: () => retryTaps++,
            ),
          ),
        ),
      );

      expect(
        find.text(UserStorage.l10n.waitingForConnectionStatus),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

      final inkWell = find
          .ancestor(
            of: find.text(UserStorage.l10n.waitingForConnectionStatus),
            matching: find.byType(InkWell),
          )
          .first;
      expect(inkWell, findsOneWidget);
      expect(tester.getSize(inkWell).height, greaterThanOrEqualTo(48));

      final semanticsNode = tester.getSemantics(inkWell);
      expect(semanticsNode.label, contains(UserStorage.l10n.retry));

      await tester.tap(inkWell);
      await tester.pump();
      expect(retryTaps, 1);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'waiting_for_network ClassicCard omits refresh icon when onRetryTap is null',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: {
              'content': 'Captura offline estática',
              'status': 'waiting_for_network',
            },
          ),
        ),
      ),
    );

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });

  testWidgets(
      'TimelineEntryItem forwards onRetryTap through NativeCardFactory for waiting_for_network cards',
      (tester) async {
    var retryTaps = 0;
    final card = TimelineCardModel(
      id: '2026/12/14.md#ts_waiting',
      html: null,
      timestamp: DateTime(2026, 12, 14, 10, 30),
      tags: const [],
      status: 'waiting_for_network',
      title: 'Nota offline',
      uiConfigs: const [
        UiConfig(
          templateId: 'classic_card',
          data: {'content': 'Conteúdo salvo offline'},
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineEntryItem(
            card: card,
            attachments: const [],
            onTap: () {},
            onRetryTap: () => retryTaps++,
          ),
        ),
      ),
    );

    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();
    expect(retryTaps, 1);

    // Also verify NativeCardFactory directly forwards onRetryTap on fallback templates.
    var fallbackTaps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NativeCardFactory.build(
            templateId: 'unknown_template',
            data: const {'content': 'Fallback offline'},
            title: 'Fallback',
            status: 'waiting_for_network',
            onRetryTap: () => fallbackTaps++,
          ),
        ),
      ),
    );
    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();
    expect(fallbackTaps, 1);
  });
}
