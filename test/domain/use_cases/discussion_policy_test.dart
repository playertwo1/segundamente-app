import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/character_model.dart';
import 'package:memex/domain/models/discussion_segment.dart';
import 'package:memex/domain/use_cases/discussion_policy.dart';
import 'package:memex/l10n/app_localizations_ext_en.dart';
import 'package:memex/l10n/app_localizations_ext_pt.dart';

void main() {
  final ptCatalog = _buildCatalog(AppLocalizationsExtPt().defaultCharacters);
  final enCatalog = _buildCatalog(AppLocalizationsExtEn().defaultCharacters);

  test('ordinary comments and short replies invite two distinct voices', () {
    for (final message in [
      'Fui ao parque ontem.',
      'Não consegui, infelizmente.'
    ]) {
      final plan = DiscussionPolicy.open(message: message, enabled: ptCatalog);
      expect(plan.invites.map((i) => i.character.id).toSet(), hasLength(2),
          reason: message);
    }
    final followup = DiscussionPolicy.open(
      message: 'Ainda não.',
      recentUserMessages: ['Estou preocupado com o prazo.'],
      enabled: ptCatalog,
    );
    expect(followup.invites.map((i) => i.character.id),
        contains('cobrador_prazo'));
    expect(followup.invites.length, greaterThanOrEqualTo(2));
    expect(
        DiscussionPolicy.open(message: 'I went downtown.', enabled: enCatalog)
            .invites,
        hasLength(2));
    expect(
        DiscussionPolicy.open(
                message: 'Fui ao parque.', enabled: ptCatalog.take(1).toList())
            .invites,
        hasLength(1));
  });

  List<CharacterModel> catalogFor(String key) =>
      key == 'en' ? enCatalog : ptCatalog;

  final fixture = jsonDecode(
    File('test/fixtures/persona_discussion_cases.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  group('persona_discussion_cases.json fixture', () {
    test('open cases satisfy expected participants, exclusions and gaps', () {
      final cases =
          (fixture['open_cases'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(cases, isNotEmpty);

      for (final c in cases) {
        final id = c['id'] as String;
        final catalog = catalogFor(c['catalog'] as String);
        final message = c['message'] as String;
        final recentUserMessages = (c['recent_user_messages'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            const <String>[];
        final recentSpeakerIds = (c['recent_speaker_ids'] as List<dynamic>?)
                ?.map((e) => e as String)
                .toList() ??
            const <String>[];

        final plan = DiscussionPolicy.open(
          message: message,
          enabled: catalog,
          recentUserMessages: recentUserMessages,
          recentSpeakerIds: recentSpeakerIds,
        );
        final ids = [for (final i in plan.invites) i.character.id];

        if (c.containsKey('expected_exclusive')) {
          expect(plan.exclusive, c['expected_exclusive'], reason: id);
        }
        if (c.containsKey('expected_count')) {
          expect(ids.length, c['expected_count'], reason: '$id -> $ids');
        }
        if (c.containsKey('expected_min_count')) {
          expect(
            ids.length,
            greaterThanOrEqualTo(c['expected_min_count'] as int),
            reason: '$id -> $ids',
          );
        }
        if (c.containsKey('expected_ids')) {
          expect(ids, c['expected_ids'], reason: id);
        }
        if (c.containsKey('expected_ids_all')) {
          expect(
            ids,
            containsAll(c['expected_ids_all'] as List<dynamic>),
            reason: '$id -> $ids',
          );
        }
        if (c.containsKey('expected_reasons')) {
          expect(
            [for (final i in plan.invites) i.reason.name],
            c['expected_reasons'],
            reason: id,
          );
        }
        if (c.containsKey('excluded_ids')) {
          for (final excluded in c['excluded_ids'] as List<dynamic>) {
            expect(ids, isNot(contains(excluded)), reason: id);
          }
        }
      }
    });

    test('next cases satisfy questioned, newTopic, exclusivity and stop rules',
        () {
      final cases =
          (fixture['next_cases'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(cases, isNotEmpty);

      for (final c in cases) {
        final id = c['id'] as String;
        final catalog = catalogFor(c['catalog'] as String);
        final byId = {for (final ch in catalog) ch.id: ch};
        final message = c['message'] as String;
        final planInvites = [
          for (final pid in c['plan_invites'] as List<dynamic>)
            (
              character: byId[pid as String]!,
              reason: InviteReason.coverage,
            ),
        ];
        final plan = (
          invites: planInvites,
          exclusive: c['plan_exclusive'] as bool,
        );
        final segments = [
          for (final raw in c['segments'] as List<dynamic>)
            DiscussionSegment(
              id: (raw as Map<String, dynamic>)['id'] as String,
              authorId: raw['author_id'] as String?,
              authorName: raw['author_name'] as String?,
              replyTo: raw['reply_to'] as String?,
              text: raw['text'] as String,
            ),
        ];

        final nextInvite = DiscussionPolicy.next(
          message: message,
          plan: plan,
          segments: segments,
          enabled: catalog,
          attempted: <String>{},
        );

        final expectedNextId = c['expected_next_id'] as String?;
        expect(nextInvite?.character.id, expectedNextId, reason: id);
        if (expectedNextId != null && c.containsKey('expected_next_reason')) {
          expect(
            nextInvite!.reason.name,
            c['expected_next_reason'],
            reason: id,
          );
        }
      }
    });

    test(
        'redundancy cases detect repetition while preserving new numbers/negations/exceptions',
        () {
      final cases = (fixture['redundancy_cases'] as List<dynamic>)
          .cast<Map<String, dynamic>>();
      expect(cases, isNotEmpty);

      for (final c in cases) {
        final id = c['id'] as String;
        final earlier = [
          for (final raw in c['earlier'] as List<dynamic>)
            DiscussionSegment(
              id: (raw as Map<String, dynamic>)['id'] as String,
              text: raw['text'] as String,
            ),
        ];
        expect(
          DiscussionPolicy.isRedundant(c['text'] as String, earlier),
          c['expected'],
          reason: id,
        );
      }
    });
  });

  group('DiscussionPolicy invariants', () {
    test('same 10+ PT catalog yields 1, 2, and 5+ voices depending on message',
        () {
      expect(ptCatalog.length, greaterThanOrEqualTo(10));

      final one = DiscussionPolicy.open(
        message: 'Como digo “bom dia” em inglês?',
        enabled: ptCatalog,
      );
      final two = DiscussionPolicy.open(
        message: 'Estou com cansaço e preciso de revisão de teste.',
        enabled: ptCatalog,
      );
      final fivePlus = DiscussionPolicy.open(
        message:
            'Estou com cansaço, preciso tomar uma decisão de arquitetura com prazo apertado, risco alto, gasto elevado e revisão de teste.',
        enabled: ptCatalog,
      );

      expect(one.invites, hasLength(1));
      expect(two.invites, hasLength(2));
      expect(fivePlus.invites.length, greaterThanOrEqualTo(5));
    });

    test('shuffling enabled never changes open or next result', () {
      final messages = [
        'Oi, bom dia',
        'xyzzy qwvz',
        'Estou com cansaço, preciso tomar uma decisão de arquitetura com prazo apertado, risco e gasto.',
        'Advogado do diabo e @curador, opinem',
        'O que vocês acham disso?',
        'Só quero falar com a Escuta atenta',
      ];
      final rng = Random(42);

      for (final msg in messages) {
        final baseline = DiscussionPolicy.open(
          message: msg,
          enabled: ptCatalog,
        );
        final baselineIds = [
          for (final i in baseline.invites)
            '${i.character.id}:${i.reason.name}',
        ];

        for (var trial = 0; trial < 10; trial++) {
          final shuffled = [...ptCatalog]..shuffle(rng);
          final actual = DiscussionPolicy.open(
            message: msg,
            enabled: shuffled,
          );
          final actualIds = [
            for (final i in actual.invites)
              '${i.character.id}:${i.reason.name}',
          ];
          expect(actual.exclusive, baseline.exclusive, reason: msg);
          expect(actualIds, baselineIds, reason: '$msg (trial $trial)');
        }
      }

      // Same stability check for next().
      final segs = [
        const DiscussionSegment(
          id: 's0',
          authorId: 'socio_tecnico',
          authorName: 'Sócio técnico',
          text: 'Fico no aparelho.',
        ),
        const DiscussionSegment(
          id: 's1',
          authorId: 'revisor_chato',
          authorName: 'Revisor chato',
          replyTo: 's0',
          text: 'E o teste de falha? E se houver perda de dados e incidente?',
        ),
      ];
      final basePlan = DiscussionPolicy.open(
        message: 'Decisão de arquitetura.',
        enabled: ptCatalog,
      );
      final baseNext = DiscussionPolicy.next(
        message: 'Decisão de arquitetura.',
        plan: basePlan,
        segments: segs,
        enabled: ptCatalog,
        attempted: <String>{},
      );
      for (var trial = 0; trial < 10; trial++) {
        final shuffled = [...ptCatalog]..shuffle(rng);
        final actualNext = DiscussionPolicy.next(
          message: 'Decisão de arquitetura.',
          plan: basePlan,
          segments: segs,
          enabled: shuffled,
          attempted: <String>{},
        );
        expect(actualNext?.character.id, baseNext?.character.id);
        expect(actualNext?.reason, baseNext?.reason);
      }
    });

    test('a next() loop recording attempted keys always terminates', () {
      final plan = DiscussionPolicy.open(
        message: 'Decisão de arquitetura.',
        enabled: ptCatalog,
      );
      final segments = <DiscussionSegment>[
        const DiscussionSegment(
          id: 's0',
          authorId: 'socio_tecnico',
          authorName: 'Sócio técnico',
          text: 'Sugiro revisar o prazo e o gasto de risco com dados.',
        ),
        const DiscussionSegment(
          id: 's1',
          authorId: 'revisor_chato',
          authorName: 'Revisor chato',
          replyTo: 's0',
          text:
              '@socio_tecnico, @advogado_diabo, @curador, vocês conferiram a leitura e o sono?',
        ),
      ];
      final attempted = <String>{};
      var steps = 0;
      final maxPossible = ptCatalog.length * InviteReason.values.length + 1;

      while (steps < maxPossible) {
        final invite = DiscussionPolicy.next(
          message: 'Decisão de arquitetura.',
          plan: plan,
          segments: segments,
          enabled: ptCatalog,
          attempted: attempted,
        );
        if (invite == null) break;

        final key = '${invite.character.id}|${invite.reason.name}';
        expect(attempted.add(key), isTrue, reason: 'Repeated key: $key');
        expect(
          invite.character.id,
          isNot(segments.last.authorId),
          reason: 'Never returns last speaker',
        );
        steps++;
      }

      expect(steps, lessThan(maxPossible));
      expect(
        DiscussionPolicy.next(
          message: 'Decisão de arquitetura.',
          plan: plan,
          segments: segments,
          enabled: ptCatalog,
          attempted: attempted,
        ),
        isNull,
      );
    });

    test('next() never returns an excluded persona or the last speaker', () {
      final plan = DiscussionPolicy.open(
        message: 'Sem o Curador, decisão de arquitetura.',
        enabled: ptCatalog,
      );
      final segs = [
        const DiscussionSegment(
          id: 's0',
          authorId: 'socio_tecnico',
          authorName: 'Sócio técnico',
          text: 'Isso liga com leitura, link e referência.',
        ),
        const DiscussionSegment(
          id: 's1',
          authorId: 'revisor_chato',
          authorName: 'Revisor chato',
          replyTo: 's0',
          text: '@curador, faz sentido essa referência?',
        ),
      ];
      final nextInvite = DiscussionPolicy.next(
        message: 'Sem o Curador, decisão de arquitetura.',
        plan: plan,
        segments: segs,
        enabled: ptCatalog,
        attempted: <String>{},
      );
      expect(nextInvite?.character.id, isNot('curador'));
      expect(nextInvite?.character.id, isNot('revisor_chato'));
      expect(nextInvite?.character.id, 'socio_tecnico');
      expect(nextInvite?.reason, InviteReason.questioned);
    });

    test('openFloor invites all positive affinities and completes up to two',
        () {
      final plan = DiscussionPolicy.open(
        message: 'Todos podem opinar sobre xyzzy qwvz?',
        enabled: ptCatalog,
      );
      expect(plan.exclusive, isFalse);
      expect(plan.invites, hasLength(2));
      expect(
        plan.invites.every((i) => i.reason == InviteReason.openFloor),
        isTrue,
      );
    });

    test(
        'citing Ana idea with a custom Ana persona keeps floor open and lets Ana participate',
        () {
      final customCatalog = [
        ...ptCatalog,
        CharacterModel(
          id: 'ana',
          name: 'Ana',
          tags: const ['estrategia'],
          persona: 'Analisa estratégias.',
          enabled: true,
        ),
      ];
      final plan = DiscussionPolicy.open(
        message: 'O que acham da ideia da Ana?',
        enabled: customCatalog,
      );
      expect(plan.exclusive, isFalse);
      expect(plan.invites.length, greaterThanOrEqualTo(2));
      expect(plan.invites.map((i) => i.character.id), contains('ana'));
    });

    test('a bare quantity never closes the group', () {
      for (final message in [
        'Tenho só duas horas para o projeto, o que vocês acham?',
        'São só as duas reuniões de amanhã, o que vocês acham?',
        'Sobraram apenas três dias, o que vocês acham?',
        'I have only two hours left, what do you all think?',
      ]) {
        final plan = DiscussionPolicy.open(
          message: message,
          enabled: ptCatalog,
        );
        expect(plan.exclusive, isFalse, reason: message);
      }
      for (final message in ['Só vocês duas, por favor', 'Só as duas opinem']) {
        final plan = DiscussionPolicy.open(
          message: message,
          enabled: ptCatalog,
        );
        expect(plan.exclusive, isTrue, reason: message);
        expect(plan.invites, hasLength(2), reason: message);
      }
    });

    test('everyday phrases do not close the group or leave anyone out', () {
      for (final message in [
        'Não é só você que decide o prazo, o que vocês acham?',
        'Só escuta o áudio e me diz o prazo, o que vocês acham?',
        'Só vocês me entendem de verdade, o que vocês acham do prazo?',
        'Only you know how hard this deadline is, what do you all think?',
      ]) {
        final plan = DiscussionPolicy.open(
          message: message,
          enabled: ptCatalog,
        );
        expect(plan.exclusive, isFalse, reason: message);
        expect(plan.invites.length, greaterThan(1), reason: message);
      }

      List<String> idsFor(String message, List<CharacterModel> catalog) => [
            for (final i
                in DiscussionPolicy.open(message: message, enabled: catalog)
                    .invites)
              i.character.id,
          ];
      final memory = ptCatalog.firstWhere(
        (c) => c.name.toLowerCase().startsWith('memória'),
      );
      final pair = [memory, ptCatalog.firstWhere((c) => c.id != memory.id)];
      const open = 'o que vocês acham?';
      expect(
        idsFor('Decidi sem memória de contexto nenhuma, $open', [
          memory.copyWith(name: 'Memória do projeto'),
          pair.last,
        ]),
        contains(memory.id),
      );
      expect(
        idsFor('Sem a ${memory.name}, $open', pair),
        isNot(contains(memory.id)),
      );
    });

    test('real multi-word names are left out only when named as such', () {
      Set<String> idsOf(String message, List<CharacterModel> catalog) => {
            for (final i
                in DiscussionPolicy.open(message: message, enabled: catalog)
                    .invites)
              i.character.id,
          };
      final memory = ptCatalog.firstWhere(
        (c) => c.name == 'Memória de contexto',
      );
      final pair = [memory, ptCatalog.firstWhere((c) => c.id != memory.id)];
      const ask = 'o que vocês acham?';
      expect(
        idsOf('Sem memória de contexto para decidir, $ask', pair),
        contains(memory.id),
      );
      expect(
        idsOf('Sem memória de contexto para esta decisão.', ptCatalog),
        isNot({memory.id}),
      );
      expect(
        idsOf(
          'Sem uma Memória de contexto, esta decisão de arquitetura trava?',
          ptCatalog,
        ),
        isNot({memory.id}),
      );
      for (final out in [
        'Sem a memória de contexto',
        'Sem Memória de contexto'
      ]) {
        expect(idsOf('$out, $ask', pair), {pair.last.id}, reason: out);
      }

      final devil = enCatalog.firstWhere((c) => c.name == "Devil's advocate");
      expect(
        idsOf("without a Devil's advocate, what is the deadline?", enCatalog),
        idsOf('what is the deadline?', enCatalog),
      );
      for (final mark in ["'", '’']) {
        expect(
          idsOf('without Devil${mark}s advocate, what is the deadline?',
              enCatalog),
          isNot(contains(devil.id)),
          reason: mark,
        );
        expect(
          idsOf('Devil${mark}s advocate, what is the deadline?', enCatalog),
          {devil.id},
          reason: mark,
        );
        final only = DiscussionPolicy.open(
          message: 'Only Devil${mark}s advocate, what is the deadline?',
          enabled: enCatalog,
        );
        expect(only.exclusive, isTrue, reason: mark);
        expect(only.invites.single.character.id, devil.id, reason: mark);
      }
    });

    test('everyday words that are also tags bring nobody by themselves', () {
      Set<String> idsOf(String message, [List<CharacterModel>? catalog]) => {
            for (final i in DiscussionPolicy.open(
              message: message,
              enabled: catalog ?? ptCatalog,
            ).invites)
              i.character.id,
          };
      final deadline = idsOf('Qual é o prazo?');
      for (final message in [
        'Me conta o prazo.',
        'Conta o prazo pra mim.',
        'O prazo é no dia 12.',
        'Qual é o dia do prazo?',
        'Bom dia, qual é o prazo?',
        'Agora conta o prazo.',
        'Ela conta que o prazo mudou.',
      ]) {
        expect(idsOf(message), deadline, reason: message);
      }
      expect(
        idsOf('What day is the deadline?', enCatalog),
        idsOf('What is the deadline?', enCatalog),
      );
      expect(idsOf('Me lembra no dia 12.'), isNot(contains('amigo_bar')));
      expect(idsOf('Como foi meu dia? Só bobagem.'), contains('amigo_bar'));
      expect(idsOf('Foi um longo dia.'), contains('amigo_bar'));
      expect(idsOf('Foi um bom dia.'), contains('amigo_bar'));
      expect(idsOf('I had a long day.', enCatalog), contains('amigo_bar'));
      expect(
        idsOf('Tenho uma conta a vencer amanhã.'),
        contains('financas_burocracia'),
      );
      expect(
        idsOf('A conta de luz venceu.').difference(deadline),
        isNotEmpty,
      );
    });

    test('a figure of speech is not a translation or venting request', () {
      for (final prose in [
        'O atraso traduz-se em custo e prazo.',
        'Esse gráfico traduz o risco do prazo.',
        'O custo de traduzir o contrato atrasa o prazo.',
      ]) {
        expect(
          [
            for (final i
                in DiscussionPolicy.open(message: prose, enabled: ptCatalog)
                    .invites)
              i.character.id,
          ],
          isNot(['tradutor']),
          reason: prose,
        );
      }
      for (final request in [
        'Traduz essa frase para o inglês',
        'Por favor, traduz isso',
        'Você traduz esse e-mail?',
        'Preciso de ajuda para traduzir o contrato',
        'Consegue traduzir isso?',
      ]) {
        expect(
          DiscussionPolicy.open(message: request, enabled: ptCatalog)
              .invites
              .single
              .character
              .id,
          'tradutor',
          reason: request,
        );
      }
      final plan = DiscussionPolicy.open(
        message: 'Essa decisão se traduz em prazo e risco.',
        enabled: ptCatalog,
      );
      expect(
        [for (final i in plan.invites) i.character.id],
        isNot(['tradutor']),
      );
      final contract = DiscussionPolicy.open(
        message: 'O contrato ficou sem conselho. O que vocês acham do prazo?',
        enabled: ptCatalog,
      );
      expect(contract.invites.length, greaterThan(1));
      expect(
        DiscussionPolicy.open(
          message: 'Traduz essa frase para o inglês',
          enabled: ptCatalog,
        ).invites.single.character.id,
        'tradutor',
      );
    });

    test('a closing question that names a persona gets its answer', () {
      final asker = ptCatalog.first;
      final asked = ptCatalog.last;
      DiscussionInvite? after(String text) => DiscussionPolicy.next(
            message: 'Oi',
            plan: (
              invites: [(character: asker, reason: InviteReason.coverage)],
              exclusive: false,
            ),
            segments: [
              DiscussionSegment(
                id: 's0',
                text: text,
                authorId: asker.id,
                authorName: asker.name,
              ),
            ],
            enabled: ptCatalog,
            attempted: const {},
          );
      final invite = after('@${asked.id}, e se os números estiverem errados?');
      expect(invite?.character.id, asked.id);
      expect(invite?.reason, InviteReason.questioned);
      expect(after('E você, qual prefere?'), isNull);
    });

    test('a shared name never answers itself', () {
      CharacterModel lia(String id, List<String> tags) => CharacterModel(
            id: id,
            name: 'Lia',
            tags: tags,
            persona: '',
            enabled: true,
          );
      final twins = [
        lia('lia_1', ['prazo']),
        lia('lia_2', ['sono']),
      ];
      expect(
        DiscussionPolicy.next(
          message: 'Oi',
          plan: (
            invites: [(character: twins[1], reason: InviteReason.fallback)],
            exclusive: false,
          ),
          segments: const [
            DiscussionSegment(
              id: 's0',
              text: 'O prazo é sexta-feira agora.',
              authorName: 'Lia',
            ),
          ],
          enabled: twins,
          attempted: const {},
        ),
        isNull,
      );
    });

    test('asking again for another view brings someone who has not spoken', () {
      final spoke = <String>[];
      final asked = <String>['Vale a pena trocar de carro agora?'];
      for (var i = 0; i < 5; i++) {
        final plan = DiscussionPolicy.open(
          message: 'Ouvir outro ponto de vista',
          enabled: ptCatalog,
          recentUserMessages: asked,
          recentSpeakerIds: spoke,
        );
        final id = plan.invites.single.character.id;
        expect(spoke, isNot(contains(id)));
        spoke.insert(0, id);
        asked.add('Ouvir outro ponto de vista');
      }
    });

    test('named exclusivity with Ana and only Ana closes the group', () {
      final customCatalog = [
        ...ptCatalog,
        CharacterModel(
          id: 'ana',
          name: 'Ana',
          tags: const ['estrategia'],
          persona: 'Analisa estratégias.',
          enabled: true,
        ),
      ];
      for (final msg in ['Só a Ana, estou exausto', 'Only Ana, I am tired']) {
        final plan = DiscussionPolicy.open(
          message: msg,
          enabled: customCatalog,
        );
        expect(plan.exclusive, isTrue, reason: msg);
        expect(plan.invites.map((i) => i.character.id), ['ana'], reason: msg);
      }
    });
  });
}

List<CharacterModel> _buildCatalog(List<Map<String, dynamic>> rawList) => [
      for (final raw in rawList)
        CharacterModel(
          id: raw['id'] as String,
          name: raw['name'] as String,
          tags: (raw['tags'] as List<dynamic>).cast<String>(),
          persona: raw['persona'] as String,
          enabled: true,
          avatar: raw['avatar'] as String?,
          interestFilter: raw['pkm_interest_filter'] as String?,
          firstMessage: raw['first_message'] as String?,
          postHistoryInstructions: raw['post_history_instructions'] as String?,
          mesExample: raw['example_dialogue'] as String?,
        ),
    ];
