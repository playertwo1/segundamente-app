import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/journal_map_entry.dart';

void main() {
  group('isValidMapCoordinate', () {
    test('accepts finite WGS-84 coordinates including boundary values', () {
      expect(isValidMapCoordinate(0, 0), isTrue);
      expect(isValidMapCoordinate(-23.5505, -46.6333), isTrue);
      expect(isValidMapCoordinate(90, 180), isTrue);
      expect(isValidMapCoordinate(-90, -180), isTrue);
    });

    test('rejects null, non-finite, and out-of-range coordinates', () {
      expect(isValidMapCoordinate(null, -46.6333), isFalse);
      expect(isValidMapCoordinate(-23.5505, null), isFalse);
      expect(isValidMapCoordinate(double.nan, 0), isFalse);
      expect(isValidMapCoordinate(0, double.infinity), isFalse);
      expect(isValidMapCoordinate(90.1, 0), isFalse);
      expect(isValidMapCoordinate(-90.1, 0), isFalse);
      expect(isValidMapCoordinate(0, 180.1), isFalse);
      expect(isValidMapCoordinate(0, -180.1), isFalse);
    });
  });

  group('groupJournalMapEntries', () {
    test('groups overlapping coordinates and sorts entries newest-first', () {
      const older = JournalMapEntry(
        id: '2026/05/01.md#ts_1',
        title: 'Morning walk',
        timestamp: 1777620000,
        latitude: -23.58741,
        longitude: -46.65761,
        placeName: 'Parque Ibirapuera',
      );
      const newer = JournalMapEntry(
        id: '2026/05/02.md#ts_1',
        title: 'Sunset coffee',
        timestamp: 1777706400,
        latitude: -23.58742,
        longitude: -46.65762,
        placeName: 'Parque Ibirapuera',
      );
      const elsewhere = JournalMapEntry(
        id: '2026/05/03.md#ts_1',
        title: 'Bookshop visit',
        timestamp: 1777792800,
        latitude: -23.56141,
        longitude: -46.65588,
        placeName: 'Avenida Paulista',
      );

      final groups = groupJournalMapEntries([older, elsewhere, newer]);

      expect(groups.length, 2);
      // Most recent group first
      expect(groups[0].placeName, 'Avenida Paulista');
      expect(groups[0].count, 1);
      expect(groups[0].entries.single.id, elsewhere.id);

      // Grouped location has newest entry first
      expect(groups[1].placeName, 'Parque Ibirapuera');
      expect(groups[1].count, 2);
      expect(groups[1].entries.map((e) => e.id).toList(), [newer.id, older.id]);
    });

    test('ignores entries with invalid coordinates', () {
      const invalid = JournalMapEntry(
        id: '2026/05/01.md#ts_1',
        title: 'Invalid',
        timestamp: 1777620000,
        latitude: 120.0,
        longitude: -46.65,
      );
      const valid = JournalMapEntry(
        id: '2026/05/02.md#ts_1',
        title: 'Valid',
        timestamp: 1777706400,
        latitude: -23.5505,
        longitude: -46.6333,
      );

      final groups = groupJournalMapEntries([invalid, valid]);
      expect(groups.length, 1);
      expect(groups.single.entries.single.id, valid.id);
    });
  });
}
