// F19-01: monta os prompts reais do app para cada situação do corpus.
// Rodar na raiz: flutter test --no-pub tools/f19_voz/exportar_prompts_test.dart
// F19_CORPUS=caminho.json troca o corpus (padrão: tools/f19_voz/corpus.json).
// Saída: build/f19/prompts.json. Nenhuma chamada de rede.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_conversation_skill.dart';
import 'package:memex/agent/character_agent/character_initiative_skill.dart';
import 'package:memex/agent/comment_agent/prompts.dart';
import 'package:memex/agent/skills/comment_agent/comment_agent_skill.dart';
import 'package:memex/agent/super_agent/prompts.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_conversation.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/domain/models/persona_daily_message.dart';
import 'package:memex/domain/use_cases/persona_daily_context_ranker.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _userName = 'Alex';

/// The app delivers replies through tools. The probe has none, so every surface
/// gets the same closing note in place of the tool call.
const _probeNote = '''
<probe_note>
Tools cannot run in this turn. Any tool work already happened and its outcome is
in <tool_results>. Output only the exact text the user will read. No JSON, no
notes.
</probe_note>''';

/// Stands in for the `Speak.messages` array on the surfaces that have bubbles.
const _bubbleNote =
    'If you send several chat bubbles, put a line with only --- between them.';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  test('exporta os prompts do corpus F19', () async {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await UserStorage.setLocale(const Locale('pt'));
    expect(UserStorage.l10n.commentLanguageInstruction,
        AppLocalizationsExtPt().commentLanguageInstruction);
    final temp = await Directory.systemTemp.createTemp('f19_voz_');
    addTearDown(() => temp.delete(recursive: true));
    await FileSystemService.init(temp.path);
    final personas = {
      for (final c in await CharacterService.instance.getAllCharacters('f19'))
        c.id: c,
    };

    final corpus = (jsonDecode(
      await File(
              Platform.environment['F19_CORPUS'] ?? 'tools/f19_voz/corpus.json')
          .readAsString(),
    ) as List)
        .cast<Map<String, dynamic>>();
    final now = DateTime(2026, 12, 22, 20, 40);
    final out = <Map<String, dynamic>>[];

    for (final item in corpus) {
      final persona = personas[item['persona']]!;
      final message = item['mensagem'] as String;
      final tools = item['ferramentas'] as String?;
      final toolBlock =
          tools == null ? '' : '\n\n<tool_results>\n$tools\n</tool_results>';
      late final String system;
      late final String user;

      switch (item['superficie']) {
        case 'chat':
          system = [
            superAgentSystemPrompt,
            '## Language\n${UserStorage.l10n.chatLanguageInstruction}',
            CharacterConversationSkill.buildMainChatParticipationPrompt(
              persona,
            ),
          ].join('\n\n');
          user = '$message$toolBlock';
        case 'direta':
          final history = (item['historico'] as List? ?? const []).cast<List>();
          system = CharacterConversationSkill.buildSystemPrompt(
            character: persona,
            userName: _userName,
          );
          user = CharacterConversationSkill.buildConversationPrompt(
            character: persona,
            userName: _userName,
            context: CharacterConversationContext(
              sourceEventId: 'private_chat:1',
              now: now,
              recentPrivateChat: [
                for (final turn in history)
                  CharacterConversationTurn(
                    content: turn[1] as String,
                    isFromCharacter: turn[0] == 'persona',
                    timestamp: now.subtract(const Duration(minutes: 5)),
                  ),
              ],
              incomingMessages: [
                CharacterConversationTurn(
                  content: message,
                  isFromCharacter: false,
                  timestamp: now,
                ),
              ],
            ),
          );
        case 'comentario':
          final skill = CommentAgentSkill(
            character: persona,
            factId: '2026/12/22.md#ts_1',
            workingDirectory: temp.path,
            userId: 'f19',
            userName: _userName,
            forceReply: true,
          );
          system = '$commentAgentSystemPrompt\n\n${skill.systemPrompt}';
          user = '# Current Comment Task\n\n## Original Post\n'
              '<user_raw_input>\n$message\n</user_raw_input>\n\n'
              '## User Request\n'
              'Leave one natural in-character comment on this private entry.';
        case 'diaria':
          system = '';
          user = PersonaDailyContextRanker.buildContextPrompt(
            character: persona,
            candidate: PersonaDailyContextCandidate(
              factId: '2026/12/20.md#ts_1',
              title: item['titulo'] as String,
              summary: message,
              timestamp: now.subtract(const Duration(days: 2)),
              kind: item['tipo'] == 'compromisso'
                  ? PersonaDailyContextKind.commitment
                  : PersonaDailyContextKind.note,
            ),
            languageCode: 'pt',
            now: now,
          );
        case 'iniciativa':
          final turn = CharacterConversationTurn(
            content: message,
            isFromCharacter: false,
            timestamp: now.subtract(const Duration(days: 1)),
          );
          final context = CharacterInitiativeContext(
            sourceEventId: 'wake:1',
            now: now,
            recentPrivateChat: [turn],
            wakeReason: item['motivo'] as String,
          );
          system = CharacterInitiativeSkill.buildSystemPrompt(
            persona,
            context,
            _userName,
          );
          // Short stand-in for CharacterAgent's private evidence prompt; the
          // decision to speak is fixed so there is always text to compare.
          user = 'You are awake and have decided to Speak now.\n\n'
              '<interaction_evidence>\n${const JsonEncoder.withIndent('  ').convert({
                'current_time': now.toIso8601String(),
                'recent_private_chat': [
                  {
                    'speaker': 'user',
                    'content': message,
                    'timestamp': turn.timestamp.toIso8601String(),
                  },
                ],
                'reason_for_this_wake': item['motivo'],
              })}\n</interaction_evidence>';
        default:
          fail('Superfície desconhecida: ${item['superficie']}');
      }
      final note = switch (item['superficie']) {
        'diaria' => '',
        'direta' || 'iniciativa' => '\n\n$_probeNote\n$_bubbleNote',
        _ => '\n\n$_probeNote',
      };
      out.add({'id': item['id'], 'system': system, 'user': '$user$note'});
    }

    final file = File('build/f19/prompts.json');
    await file.parent.create(recursive: true);
    await file.writeAsString(const JsonEncoder.withIndent(' ').convert(out));
    expect(out, hasLength(corpus.length));
  });
}
