import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/utils/toast_helper.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    EditorialAppBar bar, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.amoledTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(appBar: bar, body: const Text('body')),
      ),
    );
  }

  testWidgets('large serif title sits below the actions', (tester) async {
    await pump(
      tester,
      EditorialAppBar(
        title: 'Tags',
        actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.add))],
      ),
    );

    final title = tester.widget<Text>(find.text('Tags'));
    expect(title.style!.fontSize, 32);
    expect(tester.getTopLeft(find.text('Tags')).dx, 20);
    expect(title.style!.fontFamily, contains('Gelasio'));
    expect(
      tester.getTopLeft(find.text('Tags')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.byIcon(Icons.add)).dy),
    );
    expect(
      tester.getTopLeft(find.text('body')).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(find.text('Tags')).dy),
    );
  });

  testWidgets('a very long title at 200% text stays inside the screen',
      (tester) async {
    final title = 'Proposta de reorganização da biblioteca ' * 4;
    await pump(tester, EditorialAppBar(title: title), textScale: 2);

    expect(tester.takeException(), isNull);
    expect(tester.getTopRight(find.text(title)).dx, lessThanOrEqualTo(390));
  });

  testWidgets('a toolbar field replaces the title line', (tester) async {
    await pump(
      tester,
      const EditorialAppBar(title: null, toolbar: TextField()),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(tester.getSize(find.byType(AppBar)).height, kToolbarHeight);
  });

  testWidgets('notices use the app palette and show their text',
      (tester) async {
    await pump(tester, const EditorialAppBar(title: 'Tags'));
    final context = tester.element(find.text('body'));

    for (final (show, icon, color) in [
      (
        () => ToastHelper.showSuccess(context, 'Salvo'),
        Icons.check,
        AppColors.primary,
      ),
      (
        () => ToastHelper.showInfo(context, 'Salvo'),
        Icons.info_outline,
        AppColors.textSecondary,
      ),
      (
        () => ToastHelper.showError(context, 'Salvo'),
        Icons.error_outline,
        AppColors.danger,
      ),
    ]) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      show();
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      expect(find.text('Salvo'), findsOneWidget);
      expect(tester.widget<Icon>(find.byIcon(icon)).color, color);
      expect(
        tester.widget<SnackBar>(find.byType(SnackBar)).backgroundColor,
        HorizonteTokens.surfaceRaised,
      );
    }
  });
}
