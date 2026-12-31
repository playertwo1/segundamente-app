import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/memory/widgets/memory_screen.dart';

void main() {
  test('shows the local day, with the year', () {
    final date = DateTime.utc(2026, 1, 2, 15, 4);
    final local = date.toLocal();
    expect(
      formatMemoryDate(date),
      '${local.day.toString().padLeft(2, '0')}/01/2026',
    );
  });
}
