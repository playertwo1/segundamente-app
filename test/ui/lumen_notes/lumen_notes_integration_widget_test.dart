import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/lumen_pairing_service.dart';
import 'package:memex/domain/models/lumen_pairing.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/knowledge/view_models/knowledge_base_viewmodel.dart';
import 'package:memex/ui/knowledge/widgets/knowledge_base_screen.dart';
import 'package:memex/ui/lumen_notes/view_models/lumen_notes_viewmodel.dart';
import 'package:memex/ui/lumen_notes/widgets/lumen_notes_screen.dart';
import 'package:memex/ui/todo/view_models/todo_shortcut_settings_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_shortcut_settings_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

SyncNote _makeNote({
  required String id,
  required String title,
  int start = 1766664000000,
}) =>
    SyncNote.fromPayload({
      'id': id,
      'title': title,
      'title_edited': false,
      'start': start,
      'end': start + 1800000,
      'start_local': '2026-12-25 09:00',
      'app': 'Meet',
      'status': 'ready',
      'speakers': const [],
      'lines': const [],
      'summary': 'Synthetic summary for $title.',
      'key_points': const ['Key point'],
      'todos': const [],
      'version': 1,
      'deleted_at': null,
    });

SyncNoteComment _makeComment({
  required String id,
  required String noteId,
  required String content,
  String authorKind = 'persona',
  String characterName = 'Socio',
  String? replyToId,
  String createdAt = '2026-12-25T10:00:00.000Z',
}) =>
    SyncNoteComment.fromPayload({
      'id': id,
      'note_id': noteId,
      'character_id': authorKind == 'user' ? 'user' : 'socio_tecnico',
      'character_name': characterName,
      'author_kind': authorKind,
      'content': content,
      'reply_to_id': replyToId,
      'created_at': createdAt,
      'version': 1,
      'deleted_at': null,
    });

String _secret(int byte, int length) =>
    encodeBase64UrlNoPad(List.filled(length, byte));

LumenPairing _samplePairing() => LumenPairing.parseUri(
      'coucou://pair?v=1&host=192.168.1.10&port=4433'
      '&fp=${'a' * 64}'
      '&token=pairingtoken123456&name=Lumen-Test'
      '&relay=${Uri.encodeComponent('wss://relay.example.com')}'
      '&room=${_secret(1, LumenPairing.roomBytes)}'
      '&key=${_secret(2, LumenPairing.keyBytes)}'
      '&access=${_secret(3, LumenPairing.accessBytes)}',
      now: DateTime.utc(2026, 12, 25),
    );

class _FakeRouter implements MemexRouter {
  _FakeRouter({
    this.paired = false,
    List<SyncNote>? notes,
    Map<String, List<SyncNoteComment>>? commentsByNote,
    TodoShortcutSettings? shortcuts,
  })  : notes = notes ?? [],
        commentsByNote = commentsByNote ?? {},
        shortcuts = shortcuts ?? TodoShortcutSettings.defaults;

  bool paired;
  List<SyncNote> notes;
  final Map<String, List<SyncNoteComment>> commentsByNote;
  TodoShortcutSettings shortcuts;
  int fetchNotesCalls = 0;
  int replyCalls = 0;
  int deleteCalls = 0;
  int _replySeq = 0;

  @override
  Future<Result<LumenPairingStatus>> getLumenPairingStatus() async => Ok(
        LumenPairingStatus(
          pairing: paired ? _samplePairing() : null,
          deviceId: '11111111-1111-4111-8111-111111111111',
        ),
      );

  int syncCalls = 0;
  bool failReplies = false;
  bool failSync = false;

  @override
  Future<Result<void>> syncLumenNow() async {
    syncCalls++;
    if (failSync) return Error(StateError('synthetic offline'));
    return const Ok.v();
  }

  @override
  Future<Result<List<SyncNote>>> fetchLumenNotes() async {
    fetchNotesCalls++;
    return Ok([...notes]);
  }

  @override
  Future<Result<int>> countLumenNotes() async => Ok(notes.length);

  @override
  Future<Result<List<SyncNoteComment>>> fetchLumenNoteComments(
    String noteId,
  ) async =>
      Ok([...(commentsByNote[noteId] ?? const [])]);

  @override
  Future<Result<SyncNoteComment>> replyToLumenNote({
    required String noteId,
    required String content,
    String? replyToId,
  }) async {
    replyCalls++;
    if (failReplies) return Error(StateError('synthetic failure'));
    final comment = _makeComment(
      id: 'reply-${++_replySeq}',
      noteId: noteId,
      content: content,
      authorKind: 'user',
      characterName: 'You',
      replyToId: replyToId,
      createdAt: '2026-12-25T10:05:00.000Z',
    );
    commentsByNote.putIfAbsent(noteId, () => []).add(comment);
    return Ok(comment);
  }

  @override
  Future<Result<void>> deleteLumenNoteComment({
    required String noteId,
    required String commentId,
  }) async {
    deleteCalls++;
    commentsByNote[noteId]?.removeWhere((c) => c.id == commentId);
    return const Ok.v();
  }

  @override
  Future<Result<TodoShortcutSettings>> loadTodoShortcutSettings() async =>
      Ok(shortcuts);

  @override
  Future<Result<void>> saveTodoShortcutSettings(
    TodoShortcutSettings value,
  ) async {
    shortcuts = value;
    return const Ok.v();
  }

  @override
  Future<Result<Map<String, dynamic>>> listPkmDirectory({String? path}) async =>
      const Ok({'items': <dynamic>[]});

  @override
  Future<Result<Map<String, int>>> countPkmItems(List<String> paths) async =>
      const Ok(<String, int>{});

  @override
  Future<Result<List<Map<String, dynamic>>>> getRecentPkmFiles({
    int days = 3,
    int limit = 20,
  }) async =>
      const Ok(<Map<String, dynamic>>[]);

  @override
  Future<Result<List<Map<String, dynamic>>>> getPinnedPkmFiles() async =>
      const Ok(<Map<String, dynamic>>[]);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final locale in const [Locale('en'), Locale('pt')]) {
    group('Lumen Notes & Hooks widgets (${locale.languageCode})', () {
      setUp(() async {
        SharedPreferences.setMockInitialValues({
          'language': locale.languageCode,
        });
        await UserStorage.initL10n();
      });

      testWidgets(
          'Knowledge entry hidden when unpaired without notes, visible when paired or with notes',
          (tester) async {
        final router = _FakeRouter(paired: false, notes: []);
        final vm = KnowledgeBaseViewModel(router: router);
        await vm.fetchData();
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: KnowledgeBaseScreen(viewModel: vm),
          ),
        );
        expect(
          find.byKey(const ValueKey('knowledge_lumen_notes_row')),
          findsNothing,
        );

        // Paired with zero notes -> visible.
        router.paired = true;
        await vm.fetchData();
        await tester.pump();
        expect(
          find.byKey(const ValueKey('knowledge_lumen_notes_row')),
          findsOneWidget,
        );
        expect(
          find.text(
              locale.languageCode == 'pt' ? 'Notas do Lumen' : 'Lumen notes'),
          findsOneWidget,
        );

        // Unpaired but already has notes -> still visible.
        router.paired = false;
        router.notes = [_makeNote(id: 'n-1', title: 'Stored note')];
        await vm.fetchData();
        await tester.pump();
        expect(
          find.byKey(const ValueKey('knowledge_lumen_notes_row')),
          findsOneWidget,
        );
      });

      testWidgets(
          'LumenNotesScreen opens detail, sends reply, deletes comment after confirming, refreshes on pull without redundant reload on return',
          (tester) async {
        final note = _makeNote(id: 'note-1', title: 'Planning call');
        final initialComment = _makeComment(
          id: 'cmt-1',
          noteId: 'note-1',
          content: 'Initial persona comment',
        );
        final router = _FakeRouter(
          paired: true,
          notes: [note],
          commentsByNote: {
            'note-1': [initialComment],
          },
        );
        final vm = LumenNotesViewModel(router: router);

        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: LumenNotesScreen(viewModel: vm),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Planning call'), findsOneWidget);
        expect(router.fetchNotesCalls, 1);

        // Pull-to-refresh reloads notes.
        await tester.drag(find.byType(ListView), const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(router.fetchNotesCalls, greaterThanOrEqualTo(2));
        expect(router.syncCalls, 1, reason: 'pull must exchange with Lumen');
        final syncFailed = AppLocalizations.of(
          tester.element(find.byType(LumenNotesScreen)),
        )!
            .lumenNotesSyncFailed;
        expect(find.text(syncFailed), findsNothing);

        // A failed exchange says so and keeps the saved notes on screen.
        router.failSync = true;
        await tester.drag(find.byType(ListView), const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(find.text(syncFailed), findsOneWidget);
        expect(find.text('Planning call'), findsOneWidget);
        ScaffoldMessenger.of(tester.element(find.byType(LumenNotesScreen)))
            .removeCurrentSnackBar();
        await tester.pumpAndSettle();

        // Open detail.
        await tester.tap(find.text('Planning call'));
        await tester.pumpAndSettle();
        expect(find.text('Initial persona comment'), findsOneWidget);

        // A failed reply keeps the typed text and tells the owner.
        final hint = locale.languageCode == 'pt'
            ? 'Escreva uma resposta...'
            : 'Write a reply...';
        final sendTooltip =
            locale.languageCode == 'pt' ? 'Enviar resposta' : 'Send reply';
        await tester.enterText(
          find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.hintText == hint,
          ),
          'My instant reply',
        );
        router.failReplies = true;
        await tester.ensureVisible(find.byTooltip(sendTooltip));
        await tester.tap(find.byTooltip(sendTooltip));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(router.replyCalls, 1);
        expect(find.text('My instant reply'), findsOneWidget);
        expect(
          find.text(UserStorage.l10n.lumenNoteReplyFailed),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();

        // Send again and verify the reply appears immediately.
        router.failReplies = false;
        await tester.ensureVisible(find.byTooltip(sendTooltip));
        await tester.tap(find.byTooltip(sendTooltip));
        await tester.pumpAndSettle();

        expect(router.replyCalls, 2);
        expect(find.text('My instant reply'), findsOneWidget);

        // Delete the persona comment and verify it disappears immediately.
        final deleteTooltip = locale.languageCode == 'pt'
            ? 'Apagar comentário'
            : 'Delete comment';
        await tester.ensureVisible(find.byTooltip(deleteTooltip).first);
        await tester.tap(find.byTooltip(deleteTooltip).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(UserStorage.l10n.lumenNoteDeleteAction));
        await tester.pumpAndSettle();

        expect(router.deleteCalls, 1);
        expect(find.text('Initial persona comment'), findsNothing);

        // Navigate back and confirm no redundant list reload is triggered.
        final callsBeforeBack = router.fetchNotesCalls;
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(router.fetchNotesCalls, equals(callsBeforeBack));
      });

      testWidgets(
          'TodoShortcutSettingsPage shows Lumen warning only when paired and times are not 3 unique values',
          (tester) async {
        // Tall viewport: the warning sits below the lazy list's first screen.
        tester.view.physicalSize = const Size(800, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final expectedText = locale.languageCode == 'pt'
            ? 'Os atalhos só sincronizam com o Lumen com 3 horários diferentes'
            : 'Shortcuts only sync with Lumen with 3 different times';

        // Paired + duplicate times -> warning visible.
        final routerPairedDup = _FakeRouter(
          paired: true,
          shortcuts: TodoShortcutSettings(
            enabledDateShortcuts: {TodoDateShortcut.today},
            timeShortcutsMinutes: [540, 540, 1080],
            defaultAlertMinutes: 20,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: TodoShortcutSettingsPage(
              viewModel: TodoShortcutSettingsViewModel(router: routerPairedDup),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('todo_shortcut_lumen_warning')),
          findsOneWidget,
        );
        expect(find.text(expectedText), findsOneWidget);

        // Unpaired + duplicate times -> warning hidden.
        final routerUnpairedDup = _FakeRouter(
          paired: false,
          shortcuts: TodoShortcutSettings(
            enabledDateShortcuts: {TodoDateShortcut.today},
            timeShortcutsMinutes: [540, 540, 1080],
            defaultAlertMinutes: 20,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: TodoShortcutSettingsPage(
              viewModel:
                  TodoShortcutSettingsViewModel(router: routerUnpairedDup),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('todo_shortcut_lumen_warning')),
          findsNothing,
        );

        // Paired + 3 unique times -> warning hidden.
        final routerPairedValid = _FakeRouter(
          paired: true,
          shortcuts: TodoShortcutSettings(
            enabledDateShortcuts: {TodoDateShortcut.today},
            timeShortcutsMinutes: [540, 840, 1080],
            defaultAlertMinutes: 20,
          ),
        );
        await tester.pumpWidget(
          MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: locale,
            home: TodoShortcutSettingsPage(
              viewModel:
                  TodoShortcutSettingsViewModel(router: routerPairedValid),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('todo_shortcut_lumen_warning')),
          findsNothing,
        );
      });
    });
  }
}
