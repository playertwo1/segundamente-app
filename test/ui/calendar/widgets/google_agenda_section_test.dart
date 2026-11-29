import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/google_agenda.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/calendar/widgets/google_agenda_section.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  testWidgets('shows Google events beside a fixed message and keeps the clock',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('pt'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Scaffold(
          body: GoogleAgendaSection(
            snapshot: const GoogleAgendaSnapshot(
              link: GoogleAgendaLink.ready,
              accountEmail: 'ada@example.com',
              events: [
                GoogleAgendaEvent(
                  id: 'e1',
                  title: 'Consulta',
                  start: '2026-11-28T15:30:00-03:00',
                  allDay: false,
                  timeZone: 'America/Sao_Paulo',
                ),
              ],
            ),
            onConnect: () {},
            onDisconnect: () {},
          ),
        ),
      ),
    );

    expect(find.text('Google Agenda'), findsOneWidget);
    expect(find.textContaining('ada@example.com'), findsOneWidget);
    expect(find.textContaining('15:30 America/Sao_Paulo'), findsOneWidget);
    expect(find.textContaining('Consulta'), findsOneWidget);
    expect(find.byKey(const ValueKey('google_agenda_disconnect')), findsOneWidget);
  });
}
