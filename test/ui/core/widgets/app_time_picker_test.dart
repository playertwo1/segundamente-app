import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/core/widgets/app_time_picker.dart';

void main() {
  /// Opens the picker at 21:00 on a phone set to the 12 h clock, switches to
  /// typing and confirms [hour]:[minute].
  Future<TimeOfDay?> typeTime(
    WidgetTester tester, {
    required Locale locale,
    required String hour,
    required String minute,
  }) async {
    TimeOfDay? picked;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
          child: child!,
        ),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              picked = await showAppTimePicker(
                context: context,
                initialTime: const TimeOfDay(hour: 21, minute: 0),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.keyboard_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), hour);
    await tester.enterText(find.byType(TextField).at(1), minute);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    return picked;
  }

  testWidgets('Portuguese accepts typed afternoon hours on a 12 h phone',
      (tester) async {
    expect(
      await typeTime(tester,
          locale: const Locale('pt'), hour: '18', minute: '29'),
      const TimeOfDay(hour: 18, minute: 29),
    );
  });

  testWidgets('Portuguese keeps a typed morning hour in the morning',
      (tester) async {
    expect(
      await typeTime(tester,
          locale: const Locale('pt'), hour: '06', minute: '28'),
      const TimeOfDay(hour: 6, minute: 28),
    );
  });

  testWidgets('English on a 12 h phone still uses AM and PM', (tester) async {
    expect(
      await typeTime(tester,
          locale: const Locale('en'), hour: '6', minute: '28'),
      const TimeOfDay(hour: 18, minute: 28),
    );
  });
}
