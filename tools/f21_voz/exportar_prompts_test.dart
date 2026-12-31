// F21-01 / F21-05: exporta os 60 prompts reais do app (atual vs piloto) para
// os 6 casos inéditos x 5 personas piloto.
// Rodar na raiz: flutter test --no-pub tools/f21_voz/exportar_prompts_test.dart
// Saída: build/f21/prompts.json. Nenhuma chamada de rede nem dado pessoal.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/character_agent/character_conversation_skill.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/data/services/character_service.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/domain/models/character_conversation.dart';
import 'package:memex/domain/models/character_initiative.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _pilotIds = [
  'amigo_bar',
  'advogado_diabo',
  'escuta_atenta',
  'calmo_crise',
  'provocador_criativo',
];

const _casos = [
  'Cancelei a academia e fiquei aliviado.',
  'Meu chefe apresentou minha ideia como se fosse dele.',
  'Passei o domingo inteiro organizando fotos antigas.',
  'Estou pensando em mudar de cidade sem ter nada certo lá.',
  'Gastei demais este mês e ainda quero trocar o celular.',
  'Combinei de encontrar um amigo e deu vontade de cancelar.',
];

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  test(
      'F21: exporta 60 prompts (atual vs piloto) e verifica orcamento de tamanho',
      () async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await UserStorage.setLocale(const Locale('pt'));
    // The baseline is the incumbent tone; the pilot is on by default (D-107).
    await UserStorage.setPersonaVoicePilotEnabled(false);
    final temp = await Directory.systemTemp.createTemp('f21_export_');
    addTearDown(() => temp.delete(recursive: true));
    await FileSystemService.init(temp.path);

    final personas = {
      for (final c in await CharacterService.instance.getAllCharacters('f21'))
        c.id: c,
    };
    final now = DateTime(2026, 12, 29, 20, 45);
    final out = <Map<String, dynamic>>[];

    var atualChars = 0;
    var pilotoChars = 0;

    for (final versao in const ['atual', 'piloto']) {
      final enabled = versao == 'piloto';
      for (var i = 0; i < _casos.length; i++) {
        final entrada = _casos[i];
        for (final id in _pilotIds) {
          final persona = personas[id]!;
          final system = CharacterConversationSkill.buildSystemPrompt(
            character: persona,
            userName: 'Alex',
            pilotVoiceEnabled: enabled,
            languageCode: 'pt',
          );
          final user = CharacterConversationSkill.buildConversationPrompt(
            character: persona,
            userName: 'Alex',
            pilotVoiceEnabled: enabled,
            languageCode: 'pt',
            context: CharacterConversationContext(
              sourceEventId: 'f21:$versao:${i + 1}:$id',
              now: now,
              recentPrivateChat: const [],
              incomingMessages: [
                CharacterConversationTurn(
                  content: entrada,
                  isFromCharacter: false,
                  timestamp: now,
                ),
              ],
            ),
          );
          final totalLen = system.length + user.length;
          if (enabled) {
            pilotoChars += totalLen;
          } else {
            atualChars += totalLen;
          }
          out.add({
            'versao': versao,
            'caso': '${i + 1}',
            'id': id,
            'entrada': entrada,
            'system': system,
            'user': user,
          });
        }
      }
    }

    final file = File('build/f21/prompts.json');
    await file.parent.create(recursive: true);
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(out));

    expect(out, hasLength(60));
    expect(VoiceComposer.enabled, isFalse);
    // D-103 budget: <= +25% average input growth vs baseline.
    final growthRatio = (pilotoChars - atualChars) / atualChars;
    expect(
      growthRatio,
      lessThanOrEqualTo(0.25),
      reason:
          'Prompt size growth ${(growthRatio * 100).toStringAsFixed(1)}% exceeded +25% cap '
          '(atual=$atualChars chars, piloto=$pilotoChars chars)',
    );
  });
}
