import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/cards/templates/classic_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  testWidgets('failed classic card exposes the failure reason sheet',
      (tester) async {
    const failureReason =
        'Card Agent did not produce a completed persisted card.';

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: {
              'content': 'A card waiting for recovery.',
              'status': 'failed',
              'failure_reason': failureReason,
            },
          ),
        ),
      ),
    );

    expect(find.text(failureReason), findsNothing);

    await tester.tap(find.text(UserStorage.l10n.failedStatus));
    await tester.pumpAndSettle();

    expect(find.text(failureReason), findsOneWidget);
  });

  testWidgets(
      'waiting_for_network classic card shows refresh cue and triggers onRetryTap without triggering card onTap',
      (tester) async {
    var cardTapCount = 0;
    var retryTapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: const {
              'content': 'Offline capture waiting for connection.',
              'status': 'waiting_for_network',
            },
            onTap: () => cardTapCount++,
            onRetryTap: () => retryTapCount++,
          ),
        ),
      ),
    );

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();

    expect(retryTapCount, 1);
    expect(cardTapCount, 0);
  });

  testWidgets(
      'waiting_for_network classic card omits refresh icon when onRetryTap is null',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: {
              'content': 'Static waiting badge.',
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
}
