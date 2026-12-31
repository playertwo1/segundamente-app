import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/journal_reminder_settings.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/settings/view_models/settings_overview_viewmodel.dart';
import 'package:memex/ui/settings/widgets/personal_center_screen.dart';
import 'package:memex/ui/settings/widgets/settings_page.dart';
import 'package:memex/ui/settings/widgets/settings_search_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'language': 'pt',
      'user_id': 'Ana',
    });
    await UserStorage.initL10n();
  });

  Future<SettingsOverviewViewModel> pump(
    WidgetTester tester,
    _FakeRouter router, {
    Future<JournalReminderSettings> Function()? loadReminder,
  }) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final viewModel = SettingsOverviewViewModel(
      router: router,
      loadReminder: loadReminder ??
          () async => const JournalReminderSettings(
                enabled: true,
                hour: 7,
                minute: 5,
              ),
    );
    addTearDown(viewModel.dispose);
    await tester.pumpWidget(
      MaterialApp(home: PersonalCenterScreen(viewModel: viewModel)),
    );
    await tester.pump();
    await tester.pump();
    return viewModel;
  }

  Finder row(String title, String state) => find.byWidgetPredicate(
        (w) => w is EditorialRow && w.title == title && w.subtitle == state,
        description: '"$title" saying "$state"',
      );

  testWidgets('each group says its current state', (tester) async {
    await pump(tester, _FakeRouter());
    final l10n = UserStorage.l10n;

    expect(find.text('Ana'), findsOneWidget);
    expect(
      row(l10n.settingsGroupPersonas, '1 persona participa das conversas'),
      findsOneWidget,
    );
    expect(row(l10n.settingsGroupJournal, 'Lembrete às 07:05'), findsOneWidget);
    expect(
      row(l10n.settingsGroupVoice, l10n.settingsStateTranscriptionCloud),
      findsOneWidget,
    );
    expect(row(l10n.settingsGroupData, l10n.settingsStateBackupOff),
        findsOneWidget);
    expect(row(l10n.settingsGroupLumen, l10n.settingsStateLumenNotPaired),
        findsOneWidget);
    expect(row(l10n.settingsGroupGeneral, 'Português'), findsOneWidget);
    expect(row(l10n.settingsGroupAdvanced, l10n.settingsAdvancedSummary),
        findsOneWidget);
  });

  testWidgets('a value that cannot be read is not reported as off',
      (tester) async {
    await pump(
      tester,
      _FakeRouter(fail: true),
      loadReminder: () async => throw StateError('no access'),
    );
    final l10n = UserStorage.l10n;

    expect(find.text(l10n.settingsStateReminderOff), findsNothing);
    expect(find.text(l10n.settingsStateLumenNotPaired), findsNothing);
    expect(find.textContaining('Nenhuma persona'), findsNothing);
    // The others are still there.
    expect(row(l10n.settingsGroupGeneral, 'Português'), findsOneWidget);
  });

  testWidgets('a group opens only its own settings', (tester) async {
    await pump(tester, _FakeRouter());
    final l10n = UserStorage.l10n;
    await tester.tap(find.text(l10n.settingsGroupJournal));
    await tester.pumpAndSettle();

    expect(
      tester.widget<SettingsPage>(find.byType(SettingsPage)).section,
      SettingsSection.journal,
    );
    expect(find.text(l10n.settingsGroupJournal), findsOneWidget);
    expect(find.text(l10n.writingTemplatesTitle), findsOneWidget);
    expect(find.text(l10n.backupAndRestore), findsNothing);
    expect(find.text(l10n.languageSettings), findsNothing);
  });

  testWidgets('the search is at the top and finds a setting', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, _FakeRouter());
    final search = find.byKey(const ValueKey('settings_search_entry'));
    expect(
      tester.getTopLeft(search).dy,
      lessThan(
        tester
            .getTopLeft(find.byKey(const ValueKey('settings_profile_row')))
            .dy,
      ),
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(find.byType(SettingsSearchScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'idioma');
    await tester.pumpAndSettle();
    expect(find.text(UserStorage.l10n.languageSettings), findsOneWidget);
    handle.dispose();
  });
}

class _FakeRouter implements MemexRouter {
  _FakeRouter({this.fail = false});

  final bool fail;

  @override
  Future<String?> getUserAvatar() async =>
      fail ? throw StateError('no workspace') : null;

  @override
  Future<Result<List<CharacterModel>>> fetchCharacters() async => fail
      ? Error(StateError('no workspace'))
      : Ok([
          for (final (id, enabled) in [('a', true), ('b', false)])
            CharacterModel(
              id: id,
              name: id,
              tags: const [],
              persona: '',
              enabled: enabled,
            ),
        ]);

  @override
  Future<Result<LumenPairingStatus>> getLumenPairingStatus() async => fail
      ? Error(StateError('no keystore'))
      : const Ok(LumenPairingStatus(deviceId: 'device'));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
