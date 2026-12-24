import 'package:flutter_test/flutter_test.dart';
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
  });
}
