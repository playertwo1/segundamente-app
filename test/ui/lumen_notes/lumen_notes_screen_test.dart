import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/lumen_notes/view_models/lumen_notes_viewmodel.dart';
import 'package:memex/ui/lumen_notes/widgets/lumen_notes_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  SyncNote makeNote({
    required String id,
    required String title,
    required int start,
    required String startLocal,
    String? app,
    String? summary,
    List<String> keyPoints = const [],
    List<Map<String, dynamic>> todos = const [],
    List<Map<String, dynamic>> speakers = const [],
    List<Map<String, dynamic>> lines = const [],
  }) =>
      SyncNote.fromPayload({
        'id': id,
        'title': title,
        'title_edited': false,
        'start': start,
        'end': start + 1800000,
        'start_local': startLocal,
        'app': app,
        'status': 'ready',
        'speakers': speakers,
        'lines': lines,
        'summary': summary,
        'key_points': keyPoints,
        'todos': todos,
        'version': 1,
        'deleted_at': null,
      });

  testWidgets('renders notes sorted by start desc and opens read-only detail',
      (tester) async {
    // Phone height: the large title takes one more line than the old bar.
    tester.view.physicalSize = const Size(2400, 2300);
    addTearDown(tester.view.reset);
    final olderNote = makeNote(
      id: 'note-1',
      title: 'Planejamento antigo',
      start: 1735000000000,
      startLocal: '2026-12-24 09:00',
      app: 'Zoom',
      summary: 'Resumo da reunião anterior.',
    );
    final newerNote = makeNote(
      id: 'note-2',
      title: 'Sync semanal do produto',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
      app: 'Teams',
      summary: 'Alinhamento de entregas da semana.',
      keyPoints: ['Priorizar notas só leitura', 'Validar partes fora de ordem'],
      todos: [
        {
          'id': 't-1',
          'text': 'Enviar resumo ao time',
          'owner': 'Ana',
          'due': 'segunda',
          'done': false,
        },
        {
          'id': 't-2',
          'text': 'Fechar contrato',
          'owner': null,
          'due': null,
          'done': true,
        },
      ],
      speakers: [
        {'id': 'spk-ana', 'name': 'Ana', 'color': 0, 'is_me': true},
      ],
      lines: [
        {
          'id': 'ln-1',
          'speaker': 'spk-ana',
          'start': 5.0,
          'end': 9.2,
          'text': 'Vamos começar pelo resumo.',
        },
        {
          'id': 'ln-2',
          'speaker': 'spk-missing',
          'start': 65.4,
          'end': 70.0,
          'text': 'Fala sem speaker cadastrado.',
        },
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNotesScreen(notes: [olderNote, newerNote]),
      ),
    );

    // Newer note appears before older note.
    final newerY = tester.getTopLeft(find.text('Sync semanal do produto')).dy;
    final olderY = tester.getTopLeft(find.text('Planejamento antigo')).dy;
    expect(newerY, lessThan(olderY));
    expect(find.text('2026-12-25 14:30 · Teams'), findsOneWidget);
    expect(find.text('Alinhamento de entregas da semana.'), findsOneWidget);

    // Tap to open read-only detail.
    await tester.tap(find.text('Sync semanal do produto'));
    await tester.pumpAndSettle();

    expect(find.text('Resumo'), findsOneWidget);
    expect(find.text('Alinhamento de entregas da semana.'), findsOneWidget);
    expect(find.text('Pontos-chave'), findsOneWidget);
    expect(find.text('Priorizar notas só leitura'), findsOneWidget);
    expect(find.text('Ações (só leitura)'), findsOneWidget);
    expect(find.text('Enviar resumo ao time'), findsOneWidget);
    expect(find.text('Ana · segunda'), findsOneWidget);
    expect(find.text('Fechar contrato'), findsOneWidget);

    // Known speaker shows name + timestamp.
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('00:05'), findsOneWidget);
    expect(find.text('Vamos começar pelo resumo.'), findsOneWidget);

    // Missing speaker renders timestamp + text without raw id or fake name.
    expect(find.text('spk-missing'), findsNothing);
    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('Fala sem speaker cadastrado.'), findsOneWidget);
  });

  testWidgets('renders empty state when there are no notes', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: LumenNotesScreen(notes: []),
      ),
    );

    expect(
      find.text('Nenhuma nota do Lumen sincronizada ainda.'),
      findsOneWidget,
    );
  });

  SyncNoteComment makeComment({
    required String id,
    required String noteId,
    required String characterName,
    required String authorKind,
    required String content,
    required String createdAt,
    String? replyToId,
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

  testWidgets(
      'displays comments, falls back orphan reply to top level, and sends user reply',
      (tester) async {
    // Phone height: the large title takes one more line than the old bar.
    tester.view.physicalSize = const Size(2400, 2300);
    addTearDown(tester.view.reset);
    final note = makeNote(
      id: 'note-cmt-1',
      title: 'Revisão de arquitetura',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );
    final rootComment = makeComment(
      id: 'cmt-1',
      noteId: note.id,
      characterName: 'Sócio Técnico',
      authorKind: 'persona',
      content: 'Vale alinhar o risco antes da entrega.',
      createdAt: '2026-12-25T14:31:00.000Z',
    );
    final nestedReply = makeComment(
      id: 'cmt-2',
      noteId: note.id,
      characterName: 'Rafa',
      authorKind: 'user',
      content: 'Vou checar isso hoje.',
      replyToId: 'cmt-1',
      createdAt: '2026-12-25T14:32:00.000Z',
    );
    final orphanReply = makeComment(
      id: 'cmt-3',
      noteId: note.id,
      characterName: 'Analista',
      authorKind: 'persona',
      content: 'Resposta a comentário removido.',
      replyToId: 'cmt-deleted-missing',
      createdAt: '2026-12-25T14:33:00.000Z',
    );

    final sentReplies = <({String content, String? replyToId})>[];
    final deletedComments = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: [rootComment, nestedReply, orphanReply],
          onSendReply: (content, {replyToId}) {
            sentReplies.add((content: content, replyToId: replyToId));
          },
          onDeleteComment: (comment) {
            deletedComments.add(comment.id);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Comentários'), findsOneWidget);
    expect(find.text('Vale alinhar o risco antes da entrega.'), findsOneWidget);
    expect(find.text('Vou checar isso hoje.'), findsOneWidget);
    expect(find.text('Resposta a comentário removido.'), findsOneWidget);

    // Nested reply is indented relative to root; orphan reply falls back to top level.
    final rootX =
        tester.getTopLeft(find.byKey(const ValueKey('comment-cmt-1'))).dx;
    final nestedX =
        tester.getTopLeft(find.byKey(const ValueKey('comment-cmt-2'))).dx;
    final orphanX =
        tester.getTopLeft(find.byKey(const ValueKey('comment-cmt-3'))).dx;
    expect(nestedX, greaterThan(rootX));
    expect(orphanX, equals(rootX));

    // Tap "Responder" on root comment, type reply, and send.
    await tester.tap(find.widgetWithText(TextButton, 'Responder').first);
    await tester.pump();
    expect(find.text('Respondendo a Sócio Técnico'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byType(TextField), 'Fechado, vamos seguir assim.');
    await tester.ensureVisible(find.byTooltip('Enviar resposta'));
    await tester.tap(find.byTooltip('Enviar resposta'));
    await tester.pump();

    expect(sentReplies, [
      (content: 'Fechado, vamos seguir assim.', replyToId: 'cmt-1'),
    ]);

    // Tap delete on the first comment and confirm in the dialog.
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Apagar comentário').first);
    await tester.pumpAndSettle();
    expect(find.text('Apagar comentário?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Apagar'));
    await tester.pumpAndSettle();
    expect(deletedComments, ['cmt-1']);
  });

  test('AMOLED theme sets primaryContainer and onPrimaryContainer tokens', () {
    final scheme = AppTheme.amoledTheme.colorScheme;
    expect(scheme.primaryContainer, AppColors.chatOwnBubble);
    expect(scheme.onPrimaryContainer, AppColors.textPrimary);
  });

  testWidgets(
      'exposes heading semantics on sections, checked/unchecked semantics on todos, and >= 48x48dp comment targets at depth 3 on 360dp width',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final semantics = tester.ensureSemantics();
    try {
      final note = makeNote(
        id: 'note-a11y',
        title: 'Nota acessível',
        start: 1735100000000,
        startLocal: '2026-12-25 14:30',
        summary: 'Resumo acessível.',
        todos: [
          {'id': 't-done', 'text': 'Item concluído', 'done': true},
          {'id': 't-open', 'text': 'Item pendente', 'done': false},
        ],
      );
      final comments = [
        makeComment(
          id: 'c-0',
          noteId: note.id,
          characterName: 'Persona',
          authorKind: 'persona',
          content: 'Nível 0',
          createdAt: '2026-12-25T14:31:00Z',
        ),
        makeComment(
          id: 'c-1',
          noteId: note.id,
          characterName: 'Você',
          authorKind: 'user',
          content: 'Nível 1',
          replyToId: 'c-0',
          createdAt: '2026-12-25T14:32:00Z',
        ),
        makeComment(
          id: 'c-2',
          noteId: note.id,
          characterName: 'Persona',
          authorKind: 'persona',
          content: 'Nível 2',
          replyToId: 'c-1',
          createdAt: '2026-12-25T14:33:00Z',
        ),
        makeComment(
          id: 'c-3',
          noteId: note.id,
          characterName: 'Você',
          authorKind: 'user',
          content: 'Nível 3 profundamente aninhado',
          replyToId: 'c-2',
          createdAt: '2026-12-25T14:34:00Z',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.amoledTheme,
          home: LumenNoteDetailScreen(
            note: note,
            comments: comments,
            onSendReply: (_, {replyToId}) {},
            onDeleteComment: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify section headers expose header semantics.
      expect(
        tester.getSemantics(find.text('Resumo')),
        matchesSemantics(isHeader: true, label: 'Resumo'),
      );
      expect(
        tester.getSemantics(find.text('Ações (só leitura)')),
        matchesSemantics(isHeader: true, label: 'Ações (só leitura)'),
      );

      // Verify checked/unchecked read-only todo semantics.
      expect(
        tester.getSemantics(find.byIcon(Icons.check_box)),
        matchesSemantics(
          hasCheckedState: true,
          isChecked: true,
          isReadOnly: true,
          label: 'Concluída\nItem concluído',
        ),
      );
      expect(
        tester.getSemantics(find.byIcon(Icons.check_box_outline_blank)),
        matchesSemantics(
          hasCheckedState: true,
          isChecked: false,
          isReadOnly: true,
          label: 'Pendente\nItem pendente',
        ),
      );

      // Scroll to depth-3 comment and verify no overflow + >= 48x48dp action targets.
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final replyButtonSize =
          tester.getSize(find.widgetWithText(TextButton, 'Responder').last);
      expect(replyButtonSize.width, greaterThanOrEqualTo(48));
      expect(replyButtonSize.height, greaterThanOrEqualTo(48));

      final deleteButtonSize =
          tester.getSize(find.byTooltip('Apagar comentário').last);
      expect(deleteButtonSize.width, greaterThanOrEqualTo(48));
      expect(deleteButtonSize.height, greaterThanOrEqualTo(48));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'LumenNotesScreen caches loadNotes across rebuilds and retries via Tentar novamente',
      (tester) async {
    var calls = 0;
    var shouldFail = true;
    final loadedNote = makeNote(
      id: 'note-retry',
      title: 'Nota recuperada',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );
    Future<List<SyncNote>> loader() async {
      calls++;
      if (shouldFail) {
        throw StateError('disk failure');
      }
      return [loadedNote];
    }

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNotesScreen(loadNotes: loader, title: 'Notas 1'),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Não foi possível carregar as notas.'), findsOneWidget);
    expect(find.text('Tentar novamente'), findsOneWidget);

    // Rebuilding with the same loadNotes reference must NOT re-trigger load.
    await tester.pumpWidget(
      MaterialApp(
        home: LumenNotesScreen(loadNotes: loader, title: 'Notas 2'),
      ),
    );
    await tester.pumpAndSettle();
    expect(calls, 1);

    // Tapping "Tentar novamente" reloads and displays notes.
    shouldFail = false;
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Nota recuperada'), findsOneWidget);
  });

  testWidgets(
      'reply shows spinner while sending and preserves draft + reply target with SnackBar on error',
      (tester) async {
    final note = makeNote(
      id: 'note-reply-err',
      title: 'Nota com erro de resposta',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );
    final comment = makeComment(
      id: 'cmt-err-1',
      noteId: note.id,
      characterName: 'Sócio Técnico',
      authorKind: 'persona',
      content: 'Pergunta importante.',
      createdAt: '2026-12-25T14:31:00Z',
    );
    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: [comment],
          onSendReply: (content, {replyToId}) => completer.future,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(TextButton, 'Responder'));
    await tester.pump();
    expect(find.text('Respondendo a Sócio Técnico'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Rascunho importante');
    await tester.tap(find.byTooltip('Enviar resposta'));
    await tester.pump();

    // Spinner is shown inside the send button while in flight.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Fail the send operation.
    completer.completeError(Exception('relay offline'));
    await tester.pumpAndSettle();

    expect(
      find.text('Não foi possível enviar a resposta. Tente novamente.'),
      findsOneWidget,
    );
    // Draft text and reply target are preserved.
    expect(find.text('Respondendo a Sócio Técnico'), findsOneWidget);
    final textField = tester.widget<TextField>(find.byType(TextField));
    expect(textField.controller?.text, 'Rascunho importante');
    expect(find.byIcon(Icons.send), findsOneWidget);
  });

  testWidgets(
      'delete comment supports cancel in confirmation dialog and shows SnackBar on failure',
      (tester) async {
    final note = makeNote(
      id: 'note-del-err',
      title: 'Nota delete',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );
    final comment = makeComment(
      id: 'cmt-del-1',
      noteId: note.id,
      characterName: 'Você',
      authorKind: 'user',
      content: 'Comentário para teste de delete.',
      createdAt: '2026-12-25T14:31:00Z',
    );
    var deleteCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: [comment],
          onDeleteComment: (_) async {
            deleteCalls++;
            throw StateError('delete failed');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Cancel does not invoke callback.
    await tester.tap(find.byTooltip('Apagar comentário'));
    await tester.pumpAndSettle();
    expect(find.text('Apagar comentário?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancelar'));
    await tester.pumpAndSettle();
    expect(deleteCalls, 0);

    // Confirm invokes callback and surfaces SnackBar on failure.
    await tester.tap(find.byTooltip('Apagar comentário'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Apagar'));
    await tester.pumpAndSettle();
    expect(deleteCalls, 1);
    expect(
      find.text('Não foi possível apagar o comentário. Tente novamente.'),
      findsOneWidget,
    );
  });

  group('formatLumenNoteAsMarkdown', () {
    test('formats full note with all sections and omits unknown speaker prefix',
        () {
      final note = makeNote(
        id: 'note-md-1',
        title: 'Revisão Trimestral',
        start: 1735100000000,
        startLocal: '2026-12-25 14:30',
        app: 'Teams',
        summary: 'Resumo objetivo.',
        keyPoints: ['Ponto 1', 'Ponto 2'],
        todos: [
          {
            'id': 't1',
            'text': 'Enviar relatório',
            'owner': 'Ana',
            'due': 'sexta',
            'done': false,
          },
          {
            'id': 't2',
            'text': 'Publicar ata',
            'owner': null,
            'due': null,
            'done': true,
          },
        ],
        speakers: [
          {'id': 'spk-1', 'name': 'Ana', 'color': 0, 'is_me': true},
        ],
        lines: [
          {
            'id': 'l1',
            'speaker': 'spk-1',
            'start': 5.0,
            'end': 8.0,
            'text': 'Olá pessoal.',
          },
          {
            'id': 'l2',
            'speaker': 'spk-unknown',
            'start': 65.0,
            'end': 70.0,
            'text': 'Sem speaker.',
          },
        ],
      );

      final md = formatLumenNoteAsMarkdown(note, UserStorage.l10n);
      expect(md, contains('# Revisão Trimestral\n2026-12-25 14:30 · Teams'));
      expect(md, contains('## Resumo\n\nResumo objetivo.'));
      expect(md, contains('## Pontos-chave\n\n- Ponto 1\n- Ponto 2'));
      expect(
        md,
        contains(
          '## Ações (só leitura)\n\n- [ ] Enviar relatório (Ana · sexta)\n- [x] Publicar ata',
        ),
      );
      expect(
        md,
        contains(
          '## Transcrição\n\n- **Ana** (00:05): Olá pessoal.\n- (01:05) Sem speaker.',
        ),
      );
      expect(md, isNot(contains('spk-unknown')));
    });

    test('uses untitled fallback and omits empty sections for partial note',
        () {
      final note = makeNote(
        id: 'note-md-2',
        title: '   ',
        start: 1735100000000,
        startLocal: '',
      );

      final md = formatLumenNoteAsMarkdown(note, UserStorage.l10n);
      expect(md, equals('# Sem título'));
      expect(md, isNot(contains('## Resumo')));
      expect(md, isNot(contains('## Pontos-chave')));
      expect(md, isNot(contains('## Ações')));
      expect(md, isNot(contains('## Transcrição')));
    });
  });

  testWidgets(
      'LumenNotesScreen searches with accent folding across fields, filters by app, and clears filters',
      (tester) async {
    final teamsNote = makeNote(
      id: 'n-teams',
      title: 'Reunião de Arquitetura',
      start: 1735200000000,
      startLocal: '2026-12-26 10:00',
      app: 'Teams',
      summary: 'Decisão sobre cache local.',
      keyPoints: ['Reduzir latência'],
      todos: [
        {
          'id': 't1',
          'text': 'Medir benchmark',
          'owner': 'João',
          'due': 'segunda',
          'done': false,
        },
      ],
      speakers: [
        {'id': 's1', 'name': 'André', 'color': 0, 'is_me': false},
      ],
      lines: [
        {
          'id': 'l1',
          'speaker': 's1',
          'start': 10.0,
          'end': 15.0,
          'text': 'Precisamos isolar o parse JSON.',
        },
      ],
    );
    final zoomNote = makeNote(
      id: 'n-zoom',
      title: 'Design Critique',
      start: 1735100000000,
      startLocal: '2026-12-25 16:00',
      app: 'Zoom',
      summary: 'Ajustes de contraste AMOLED.',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNotesScreen(notes: [zoomNote, teamsNote]),
      ),
    );
    await tester.pumpAndSettle();

    // App filter chips shown because there are 2 distinct non-empty apps.
    expect(
        find.byKey(const ValueKey('lumen_notes_app_filters')), findsOneWidget);
    expect(find.text('Todos'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Teams'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Zoom'), findsOneWidget);

    // Accent-folded search matching title ("reuniao" -> "Reunião").
    await tester.enterText(
      find.byKey(const ValueKey('lumen_notes_search_field')),
      'reuniao',
    );
    await tester.pump();
    expect(find.text('Reunião de Arquitetura'), findsOneWidget);
    expect(find.text('Design Critique'), findsNothing);

    // Matches speaker name ("andre" -> "André").
    await tester.enterText(
      find.byKey(const ValueKey('lumen_notes_search_field')),
      'andre',
    );
    await tester.pump();
    expect(find.text('Reunião de Arquitetura'), findsOneWidget);

    // Matches transcript line text.
    await tester.enterText(
      find.byKey(const ValueKey('lumen_notes_search_field')),
      'parse json',
    );
    await tester.pump();
    expect(find.text('Reunião de Arquitetura'), findsOneWidget);

    // Non-matching query shows empty-search state with clear button.
    await tester.enterText(
      find.byKey(const ValueKey('lumen_notes_search_field')),
      'inexistente-xyz',
    );
    await tester.pump();
    expect(
      find.text('Nenhuma nota do Lumen corresponde à busca.'),
      findsOneWidget,
    );
    expect(
      find.text('Nenhuma nota do Lumen sincronizada ainda.'),
      findsNothing,
    );

    // Clear button restores full chronologically sorted list.
    await tester.tap(
      find.byKey(const ValueKey('lumen_notes_clear_filters_button')),
    );
    await tester.pump();
    expect(find.text('Reunião de Arquitetura'), findsOneWidget);
    expect(find.text('Design Critique'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Reunião de Arquitetura')).dy,
      lessThan(tester.getTopLeft(find.text('Design Critique')).dy),
    );

    // Filter by source app chip.
    await tester.tap(find.widgetWithText(FilterChip, 'Zoom'));
    await tester.pump();
    expect(find.text('Design Critique'), findsOneWidget);
    expect(find.text('Reunião de Arquitetura'), findsNothing);

    // Clear via search bar suffix icon.
    await tester.tap(find.byKey(const ValueKey('lumen_notes_search_clear')));
    await tester.pump();
    expect(find.text('Reunião de Arquitetura'), findsOneWidget);
    expect(find.text('Design Critique'), findsOneWidget);
  });

  testWidgets('hides app filter chips when notes span only one source app',
      (tester) async {
    final n1 = makeNote(
      id: 'n1',
      title: 'Nota 1',
      start: 1735200000000,
      startLocal: '2026-12-26 10:00',
      app: 'Teams',
    );
    final n2 = makeNote(
      id: 'n2',
      title: 'Nota 2',
      start: 1735100000000,
      startLocal: '2026-12-25 10:00',
      app: 'Teams',
    );

    await tester.pumpWidget(
      MaterialApp(home: LumenNotesScreen(notes: [n1, n2])),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('lumen_notes_app_filters')), findsNothing);
  });

  testWidgets(
      'LumenNoteDetailScreen exposes SelectionArea, copies Markdown, shares Markdown, and handles errors',
      (tester) async {
    final note = makeNote(
      id: 'note-export',
      title: 'Sync de Produto',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
      summary: 'Resumo para exportar.',
    );

    String? copiedText;
    String? sharedText;
    String? sharedSubject;
    var failShare = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          onCopyMarkdown: (md) async {
            copiedText = md;
          },
          onShareMarkdown: (md, {subject}) async {
            if (failShare) throw StateError('share unavailable');
            sharedText = md;
            sharedSubject = subject;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(SelectionArea), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('lumen_note_copy_action')));
    await tester.pumpAndSettle();
    expect(copiedText, contains('# Sync de Produto'));
    expect(copiedText, contains('Resumo para exportar.'));
    expect(
      find.text('Nota copiada para a área de transferência.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('lumen_note_share_action')));
    await tester.pumpAndSettle();
    expect(sharedText, contains('# Sync de Produto'));
    expect(sharedSubject, 'Sync de Produto');

    // Share failure shows non-crashing SnackBar.
    failShare = true;
    await tester.tap(find.byKey(const ValueKey('lumen_note_share_action')));
    await tester.pumpAndSettle();
    expect(
      find.text('Não foi possível compartilhar a nota.'),
      findsOneWidget,
    );
  });

  testWidgets(
      'LumenNoteDetailScreen shows comment loading indicator, accessible error card with >= 48dp Retry, and empty state only when loaded',
      (tester) async {
    final note = makeNote(
      id: 'note-cmt-state',
      title: 'Nota de comentários',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );

    // 1. Loading state: spinner shown, no empty-comments text.
    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: const [],
          isLoadingComments: true,
        ),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Carregando comentários...'), findsOneWidget);
    expect(find.text('Nenhum comentário ainda.'), findsNothing);

    // 2. Error state: error card + >= 48x48dp Retry button, no empty-comments text.
    var retryCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: const [],
          commentsError: 'timeout',
          onRetryLoadComments: () => retryCalls++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('lumen_note_comments_error_card')),
      findsOneWidget,
    );
    expect(
      find.text('Não foi possível carregar os comentários.'),
      findsOneWidget,
    );
    expect(find.text('Nenhum comentário ainda.'), findsNothing);

    final retryFinder = find.byKey(const ValueKey('lumen_note_comments_retry'));
    final retrySize = tester.getSize(retryFinder);
    expect(retrySize.width, greaterThanOrEqualTo(48));
    expect(retrySize.height, greaterThanOrEqualTo(48));

    await tester.tap(retryFinder);
    await tester.pump();
    expect(retryCalls, 1);

    // 3. Loaded with no comments and no error: shows empty message.
    await tester.pumpWidget(
      MaterialApp(
        home: LumenNoteDetailScreen(
          note: note,
          comments: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nenhum comentário ainda.'), findsOneWidget);
  });

  testWidgets(
      'LumenNotesScreen displays non-blocking error banner with Retry above cached notes',
      (tester) async {
    final cachedNote = makeNote(
      id: 'note-cached',
      title: 'Nota em cache',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );
    final router = _TestLumenRouter(notes: [cachedNote]);
    final vm = LumenNotesViewModel(router: router);
    addTearDown(vm.dispose);

    await tester.pumpWidget(
      MaterialApp(home: LumenNotesScreen(viewModel: vm)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nota em cache'), findsOneWidget);
    expect(
        find.byKey(const ValueKey('lumen_notes_error_banner')), findsNothing);

    // Trigger a failed reload while cached notes remain visible.
    router.failFetchNotes = true;
    await vm.loadNotes();
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('lumen_notes_error_banner')),
      findsOneWidget,
    );
    expect(find.text('Nota em cache'), findsOneWidget);

    final retryFinder =
        find.byKey(const ValueKey('lumen_notes_error_banner_retry'));
    final retrySize = tester.getSize(retryFinder);
    expect(retrySize.width, greaterThanOrEqualTo(48));
    expect(retrySize.height, greaterThanOrEqualTo(48));

    // Tap Retry after fixing error clears the banner.
    router.failFetchNotes = false;
    await tester.tap(retryFinder);
    await tester.pumpAndSettle();
    expect(
        find.byKey(const ValueKey('lumen_notes_error_banner')), findsNothing);
    expect(find.text('Nota em cache'), findsOneWidget);
  });

  testWidgets(
      'LumenNoteDetailScreen PopScope guards unsaved reply draft and pops immediately when empty',
      (tester) async {
    final note = makeNote(
      id: 'note-pop',
      title: 'Nota com rascunho',
      start: 1735100000000,
      startLocal: '2026-12-25 14:30',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LumenNoteDetailScreen(
                    note: note,
                    comments: const [],
                    onSendReply: (_, {replyToId}) {},
                  ),
                ),
              ),
              child: const Text('Abrir nota'),
            ),
          ),
        ),
      ),
    );

    // 1. Open and pop immediately with empty reply field -> no dialog.
    await tester.tap(find.text('Abrir nota'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Abrir nota'), findsOneWidget);

    // 2. Open, type draft, tap back -> shows discard confirmation dialog.
    await tester.tap(find.text('Abrir nota'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Rascunho não enviado');
    await tester.pump();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Descartar resposta?'), findsOneWidget);

    // Choose "Continuar editando" -> stays on detail with draft preserved.
    await tester.tap(find.text('Continuar editando'));
    await tester.pumpAndSettle();
    expect(find.text('Nota com rascunho'), findsOneWidget);
    expect(find.text('Rascunho não enviado'), findsOneWidget);

    // Tap back again and choose "Descartar" -> pops to previous route.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartar'));
    await tester.pumpAndSettle();
    expect(find.text('Abrir nota'), findsOneWidget);
  });
}

class _TestLumenRouter implements MemexRouter {
  _TestLumenRouter({required this.notes});

  final List<SyncNote> notes;
  bool failFetchNotes = false;

  @override
  Future<Result<List<SyncNote>>> fetchLumenNotes() async {
    if (failFetchNotes) {
      return Error(StateError('disk failure'));
    }
    return Ok(notes);
  }

  @override
  Future<Result<void>> syncLumenNow() async => const Ok.v();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
