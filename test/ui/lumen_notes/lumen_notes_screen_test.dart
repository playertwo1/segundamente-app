import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/lumen_notes/widgets/lumen_notes_screen.dart';

void main() {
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('pt'),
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('pt'),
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

    // Tap delete on the first comment.
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Apagar comentário').first);
    await tester.pump();
    expect(deletedComments, ['cmt-1']);
  });
}
