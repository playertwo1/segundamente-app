import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
    await initializeDateFormatting();
  });

  test('a future card shows its date, not only the weekday', () {
    final future = DateTime.now().add(const Duration(days: 20));
    final text = TimelineCardModel(
      id: 'c',
      timestamp: future,
      tags: const [],
      status: 'completed',
      uiConfigs: const [],
    ).displayTime(UserStorage.l10n);

    expect(text, contains('/'));
  });
}
