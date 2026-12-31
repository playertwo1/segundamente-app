import 'package:flutter_test/flutter_test.dart';
import 'package:memex/agent/voice_composer.dart';
import 'package:memex/domain/use_cases/persona_daily_scheduler.dart';

String _greet(String name, String languageCode, DateTime date) =>
    PersonaDailyScheduler.localFallbackGreeting(
      characterName: name,
      languageCode: languageCode,
      date: date,
    );

/// Consecutive calendar days from [start] at [hour], built through the
/// DateTime constructor so month, year and leap-day rollovers match the
/// calendar.
List<DateTime> _days(DateTime start, int count, {int hour = 9}) => [
      for (var i = 0; i < count; i++)
        DateTime(start.year, start.month, start.day + i, hour),
    ];

/// The greeting with the persona name swapped for a marker, so two personas
/// can be compared by their variation alone.
String _shape(String name, String languageCode, DateTime date) =>
    _greet(name, languageCode, date).replaceAll(name, '{name}');

void main() {
  group('PersonaDailyScheduler.localFallbackGreeting', () {
    test('never repeats the previous day greeting across 400 days', () {
      for (final start in [DateTime(2026, 10, 1), DateTime(2027, 12, 1)]) {
        for (final languageCode in ['pt', 'en']) {
          for (final name in ['Aria', '', 'Lumen']) {
            final greetings = [
              for (final day in _days(start, 400))
                _greet(name, languageCode, day),
            ];
            for (var i = 1; i < greetings.length; i++) {
              expect(
                greetings[i],
                isNot(greetings[i - 1]),
                reason: '$languageCode "$name" from $start, day $i',
              );
            }
          }
        }
      }
    });

    test('changes across month, year, and leap-day boundaries', () {
      final boundaries = [
        [DateTime(2026, 2, 28), DateTime(2026, 3, 1)],
        [DateTime(2026, 12, 31), DateTime(2027, 1, 1)],
        [DateTime(2028, 2, 28), DateTime(2028, 2, 29)],
        [DateTime(2028, 2, 29), DateTime(2028, 3, 1)],
      ];
      for (final languageCode in ['pt', 'en']) {
        for (final name in ['Aria', '']) {
          for (final pair in boundaries) {
            expect(
              _greet(name, languageCode, pair[1]),
              isNot(_greet(name, languageCode, pair[0])),
              reason: '$languageCode "$name" ${pair[0]} -> ${pair[1]}',
            );
          }
        }
      }
    });

    test('depends on the local calendar day, not on the hour', () {
      for (final languageCode in ['pt', 'en']) {
        expect(
          _greet('Aria', languageCode, DateTime(2026, 12, 31, 0, 5)),
          _greet('Aria', languageCode, DateTime(2026, 12, 31, 23, 55)),
          reason: languageCode,
        );
        expect(
          _greet('Aria', languageCode, DateTime(2026, 12, 31, 23, 55)),
          isNot(_greet('Aria', languageCode, DateTime(2027, 1, 1, 0, 5))),
          reason: languageCode,
        );
      }
    });

    test('has six distinct variations per language for one persona', () {
      for (final languageCode in ['pt', 'en']) {
        for (final name in ['Aria', '']) {
          final texts = {
            for (final day in _days(DateTime(2026, 12, 23), 6))
              _greet(name, languageCode, day),
          };
          expect(texts, hasLength(6), reason: '$languageCode "$name"');
        }
      }
    });

    test('gives personas different variations on the same day', () {
      // Two names can share a variation (six buckets), so the check spans a
      // group of personas rather than one pair.
      const names = ['Aria', 'Lumen', 'Sofia', 'Iris', 'Nina', 'Vera'];
      final day = DateTime(2026, 12, 23);
      for (final languageCode in ['pt', 'en']) {
        final shapes = {
          for (final name in names) _shape(name, languageCode, day),
        };
        expect(shapes.length, greaterThan(1), reason: languageCode);
      }
    });

    test('uses the persona name only when there is one, trimmed', () {
      for (final languageCode in ['pt', 'en']) {
        for (final day in _days(DateTime(2026, 12, 23), 6)) {
          final named = _greet('  Aria  ', languageCode, day);
          expect(named, contains('Aria'));
          expect(named, isNot(contains('  ')));

          final unnamed = _greet('', languageCode, day);
          expect(unnamed, isNot(contains('Aria')));
          expect(unnamed, isNot(contains(',')));
        }
      }
    });

    test('stays brief, invents no reason, and promises nothing', () {
      const forbiddenPt = [
        'anotação',
        'registro',
        'ideia',
        'lembr',
        'prazo',
        'prometo',
        'combinamos',
        'ontem',
        'semana',
        'guardar',
      ];
      const forbiddenEn = [
        'note',
        'idea',
        'remember',
        'deadline',
        'promise',
        'yesterday',
        'last week',
        'save',
      ];
      for (final day in _days(DateTime(2026, 12, 23), 6)) {
        for (final name in ['Aria', '']) {
          final pt = _greet(name, 'pt', day).toLowerCase();
          final en = _greet(name, 'en', day).toLowerCase();
          expect(pt.length, lessThan(80), reason: pt);
          expect(en.length, lessThan(80), reason: en);
          for (final word in forbiddenPt) {
            expect(pt, isNot(contains(word)), reason: pt);
          }
          for (final word in forbiddenEn) {
            expect(en, isNot(contains(word)), reason: en);
          }
        }
      }
    });

    test('maps any pt locale to Portuguese and any other to English', () {
      final day = DateTime(2026, 12, 23);
      expect(
        _greet('Aria', 'pt_BR', day),
        _greet('Aria', 'pt', day),
      );
      expect(
        _greet('Aria', 'en_US', day),
        _greet('Aria', 'en', day),
      );
      expect(_greet('Aria', 'en_US', day), isNot(_greet('Aria', 'pt_BR', day)));
    });

    group('F21 pilot personas', () {
      const pilotNames = <String, String>{
        'amigo_bar': 'Amigo de bar',
        'advogado_diabo': 'Advogado do diabo',
        'escuta_atenta': 'Escuta atenta',
        'calmo_crise': 'Calmo em incidentes',
        'provocador_criativo': 'Provocador criativo',
      };

      const forbiddenPt = [
        'anotação',
        'registro',
        'ideia',
        'lembr',
        'prazo',
        'prometo',
        'combinamos',
        'ontem',
        'semana',
        'guardar',
      ];

      test('returns 6 distinct, question-free PT-BR lines per pilot persona',
          () {
        expect(pilotNames.keys.toSet(), VoiceComposer.pilotCharacterIds);

        final allPilotLines = <String>{};
        for (final entry in pilotNames.entries) {
          final texts = <String>{};
          for (final day in _days(DateTime(2026, 12, 23), 6)) {
            final line = PersonaDailyScheduler.localFallbackGreeting(
              characterId: entry.key,
              characterName: entry.value,
              languageCode: 'pt_BR',
              date: day,
              pilotVoiceEnabled: true,
            );
            final lower = line.toLowerCase();
            expect(line.trim(), isNotEmpty, reason: entry.key);
            expect(line, isNot(contains('?')),
                reason: '${entry.key}: "$line" must not ask a question');
            expect(line.length, lessThan(80),
                reason: '${entry.key}: "$line" should stay brief');
            for (final word in forbiddenPt) {
              expect(lower, isNot(contains(word)),
                  reason: '${entry.key}: "$line" contains "$word"');
            }
            texts.add(line);
          }
          expect(texts, hasLength(6), reason: entry.key);
          allPilotLines.addAll(texts);
        }
        // All 30 lines across the 5 pilot personas are unique.
        expect(allPilotLines, hasLength(30));
      });

      test('respects persona-specific F21 voice rules', () {
        for (final day in _days(DateTime(2026, 12, 23), 6)) {
          final escuta = PersonaDailyScheduler.localFallbackGreeting(
            characterId: 'escuta_atenta',
            characterName: 'Escuta atenta',
            languageCode: 'pt',
            date: day,
            pilotVoiceEnabled: true,
          );
          final escutaWords = escuta.trim().split(RegExp(r'\s+'));
          expect(escutaWords.length, lessThanOrEqualTo(12), reason: escuta);
          expect(escuta.toLowerCase(), isNot(contains('tô aqui')),
              reason: escuta);

          final calmo = PersonaDailyScheduler.localFallbackGreeting(
            characterId: 'calmo_crise',
            characterName: 'Calmo em incidentes',
            languageCode: 'pt',
            date: day,
            pilotVoiceEnabled: true,
          );
          expect(calmo.toLowerCase(), isNot(contains('incidente')),
              reason: calmo);

          final advogado = PersonaDailyScheduler.localFallbackGreeting(
            characterId: 'advogado_diabo',
            characterName: 'Advogado do diabo',
            languageCode: 'pt',
            date: day,
            pilotVoiceEnabled: true,
          ).toLowerCase();
          expect(advogado, isNot(startsWith('discordo')), reason: advogado);
          expect(advogado, isNot(contains('talvez')), reason: advogado);
          expect(advogado, isNot(contains('pode ser')), reason: advogado);

          final provocador = PersonaDailyScheduler.localFallbackGreeting(
            characterId: 'provocador_criativo',
            characterName: 'Provocador criativo',
            languageCode: 'pt',
            date: day,
            pilotVoiceEnabled: true,
          ).toLowerCase();
          for (final banned in [
            'e se',
            'imagina',
            'desafio',
            'fica decretado'
          ]) {
            expect(provocador, isNot(startsWith(banned)), reason: provocador);
          }
        }
      });

      test('rotates daily without consecutive repeats across 400 days', () {
        for (final entry in pilotNames.entries) {
          final greetings = [
            for (final day in _days(DateTime(2026, 10, 1), 400))
              PersonaDailyScheduler.localFallbackGreeting(
                characterId: entry.key,
                characterName: entry.value,
                languageCode: 'pt',
                date: day,
                pilotVoiceEnabled: true,
              ),
          ];
          for (var i = 1; i < greetings.length; i++) {
            expect(
              greetings[i],
              isNot(greetings[i - 1]),
              reason: '${entry.key} repeated on day $i',
            );
          }
        }
      });

      test('honors VoiceComposer.enabled when pilotVoiceEnabled is omitted',
          () {
        final previous = VoiceComposer.enabled;
        addTearDown(() => VoiceComposer.enabled = previous);
        final day = DateTime(2026, 12, 23);

        VoiceComposer.enabled = true;
        final enabledLine = PersonaDailyScheduler.localFallbackGreeting(
          characterId: 'amigo_bar',
          characterName: 'Amigo de bar',
          languageCode: 'pt',
          date: day,
        );
        expect(enabledLine, isNot(contains('?')));

        VoiceComposer.enabled = false;
        final disabledLine = PersonaDailyScheduler.localFallbackGreeting(
          characterId: 'amigo_bar',
          characterName: 'Amigo de bar',
          languageCode: 'pt',
          date: day,
        );
        expect(disabledLine, _greet('Amigo de bar', 'pt', day));
      });

      test(
          'falls back to incumbent templates when disabled, non-pilot, or English',
          () {
        final day = DateTime(2026, 12, 23);
        for (final entry in pilotNames.entries) {
          // Pilot explicitly disabled -> incumbent PT template.
          expect(
            PersonaDailyScheduler.localFallbackGreeting(
              characterId: entry.key,
              characterName: entry.value,
              languageCode: 'pt',
              date: day,
              pilotVoiceEnabled: false,
            ),
            _greet(entry.value, 'pt', day),
            reason: '${entry.key} with pilot disabled',
          );

          // English locale with pilot enabled -> incumbent EN template.
          expect(
            PersonaDailyScheduler.localFallbackGreeting(
              characterId: entry.key,
              characterName: entry.value,
              languageCode: 'en_US',
              date: day,
              pilotVoiceEnabled: true,
            ),
            _greet(entry.value, 'en_US', day),
            reason: '${entry.key} in English',
          );
        }

        // Non-pilot character with pilot enabled -> incumbent PT template.
        expect(
          PersonaDailyScheduler.localFallbackGreeting(
            characterId: 'aria',
            characterName: 'Aria',
            languageCode: 'pt',
            date: day,
            pilotVoiceEnabled: true,
          ),
          _greet('Aria', 'pt', day),
        );
      });
    });
  });
}
