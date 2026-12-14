import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/html_templates.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'pt'});
    await UserStorage.initL10n();
  });

  test('retryCard optimistically transitions failed HTML card to processing',
      () async {
    final retriedIds = <String>[];
    final vm = TimelineViewModel.forTest(
      retryCard: (cardId) async {
        retriedIds.add(cardId);
        return const Ok.v();
      },
    );
    addTearDown(vm.dispose);

    final failedCard = TimelineCardModel(
      id: '2026/12/14.md#ts_1',
      html: getFallbackCardHtml('Foto do quadro branco'),
      timestamp: DateTime(2026, 12, 14, 14, 22),
      tags: const [],
      status: 'failed',
      title: 'Quadro branco',
      uiConfigs: const [],
      rawText: 'Foto do quadro branco',
      failureReason: 'timeout',
    );
    vm.addCard(failedCard);

    final result = await vm.retryCard(failedCard.id);

    expect(result.isOk, isTrue);
    expect(retriedIds, [failedCard.id]);
    expect(vm.cards.single.status, 'processing');
    expect(vm.cards.single.failureReason, isNull);
    expect(vm.cards.single.html, contains('processing-card'));
    expect(vm.cards.single.html, contains('Foto do quadro branco'));
  });

  test('retryCard restores previous failed card when router retry fails',
      () async {
    final vm = TimelineViewModel.forTest(
      retryCard: (_) async => Error(Exception('queue unavailable')),
    );
    addTearDown(vm.dispose);

    final failedCard = TimelineCardModel(
      id: '2026/12/14.md#ts_2',
      html: getFallbackCardHtml('Nota com erro'),
      timestamp: DateTime(2026, 12, 14, 14, 25),
      tags: const [],
      status: 'failed',
      uiConfigs: const [],
      rawText: 'Nota com erro',
      failureReason: 'network error',
    );
    vm.addCard(failedCard);

    final result = await vm.retryCard(failedCard.id);

    expect(result.isError, isTrue);
    expect(vm.cards.single.status, 'failed');
    expect(vm.cards.single.failureReason, 'network error');
    expect(vm.cards.single.html, contains('fallback-card'));
  });
}
