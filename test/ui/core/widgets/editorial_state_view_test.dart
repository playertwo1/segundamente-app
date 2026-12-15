import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/widgets/editorial_state_view.dart';

void main() {
  testWidgets('renders warm gray message and amber 48dp retry button', (
    tester,
  ) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: EditorialStateView(
            message: 'Não foi possível carregar.',
            actionLabel: 'Tentar novamente',
            onAction: () => tapped++,
          ),
        ),
      ),
    );

    final messageText = tester.widget<Text>(
      find.text('Não foi possível carregar.'),
    );
    expect(messageText.style?.color, AppColors.textSecondary);

    final buttonFinder = find.widgetWithText(TextButton, 'Tentar novamente');
    expect(buttonFinder, findsOneWidget);
    expect(tester.getSize(buttonFinder).height, greaterThanOrEqualTo(48));

    final buttonLabel = tester.widget<Text>(find.text('Tentar novamente'));
    expect(buttonLabel.style?.color, AppColors.primary);

    await tester.tap(buttonFinder);
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('omits action button when actionLabel is null', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: EditorialStateView(message: 'Nada por aqui.'),
        ),
      ),
    );

    expect(find.text('Nada por aqui.'), findsOneWidget);
    expect(find.byType(TextButton), findsNothing);
  });

  testWidgets('supports pull-to-refresh via onRefresh', (tester) async {
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: EditorialStateView(
            message: 'Erro ao carregar.',
            actionLabel: 'Tentar novamente',
            onAction: () {},
            onRefresh: () async {
              refreshed++;
            },
          ),
        ),
      ),
    );

    expect(find.byType(RefreshIndicator), findsOneWidget);
    final scrollView = tester.widget<SingleChildScrollView>(
      find.byType(SingleChildScrollView),
    );
    expect(scrollView.physics, isA<AlwaysScrollableScrollPhysics>());

    await tester.fling(
      find.text('Erro ao carregar.'),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();
    expect(refreshed, 1);
  });

  testWidgets('scrollable mode works inside an outer RefreshIndicator', (
    tester,
  ) async {
    var refreshed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AppColors.background,
          body: RefreshIndicator(
            onRefresh: () async {
              refreshed++;
            },
            child: const EditorialStateView(
              message: 'Vazio.',
              scrollable: true,
            ),
          ),
        ),
      ),
    );

    await tester.fling(find.text('Vazio.'), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();
    expect(refreshed, 1);
  });
}
