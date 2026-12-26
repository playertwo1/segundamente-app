import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/sync_contract_v11.dart';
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
}
