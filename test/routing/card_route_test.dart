import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:memex/routing/routes.dart';

void main() {
  const cardId = '2026/12/24.md#ts_1';

  testWidgets('a record id with slashes and # opens its detail',
      (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, __) => const Text('home')),
        GoRoute(
          path: '${AppRoutes.timelineCardDetail}/:id',
          builder: (_, state) => Text('card ${state.pathParameters['id']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    router.push(AppRoutes.timelineCardDetailFor(cardId));
    await tester.pumpAndSettle();

    expect(find.text('card $cardId'), findsOneWidget);
  });

  test('chat links give back the record id, encoded or not', () {
    expect(AppRoutes.cardIdFromLink('memex://card/$cardId'), cardId);
    expect(
      AppRoutes.cardIdFromLink(
        'memex://card/${Uri.encodeComponent(cardId)}',
      ),
      cardId,
    );
    expect(AppRoutes.cardIdFromLink('memex://card/100%'), '100%');
    expect(AppRoutes.cardIdFromLink('memex://card/'), isNull);
    expect(AppRoutes.cardIdFromLink('https://example.com/card/1'), isNull);
  });
}
