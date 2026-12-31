import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/widgets/horizonte_header.dart';
import 'package:memex/ui/horizonte/widgets/tab_shift.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  Widget host(int index, {bool reduced = false}) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: TabShift(
            index: index,
            child: IndexedStack(
              index: index,
              children: const [
                Align(alignment: Alignment.topLeft, child: TextField()),
                Align(alignment: Alignment.topLeft, child: Text('two')),
              ],
            ),
          ),
        ),
      );

  testWidgets('content comes from the side of the chosen tab and settles',
      (tester) async {
    await tester.pumpWidget(Material(child: host(0)));
    await tester.enterText(find.byType(TextField), 'kept');
    await tester.pumpWidget(Material(child: host(1)));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.text('two')).dx, greaterThan(0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('two')).dx, 0);

    await tester.pumpWidget(Material(child: host(0)));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.byType(TextField)).dx, lessThan(0));
    await tester.pumpAndSettle();
    expect(find.text('kept'), findsOneWidget);
  });

  testWidgets('reduced motion does not move the content', (tester) async {
    await tester.pumpWidget(Material(child: host(0, reduced: true)));
    await tester.pumpWidget(Material(child: host(1, reduced: true)));
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.getTopLeft(find.text('two')).dx, 0);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('the brand sun only sways while the AI works', (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: Material(child: HorizonteHeader())));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(const MaterialApp(
        home: Material(child: HorizonteHeader(isOrbitActive: true))));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
  });
}
