import 'dart:async';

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

  test('resumeOfflineCaptures reloads timeline when tasks are resumed',
      () async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final vm = TimelineViewModel.forTest(
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return const Ok(<TimelineCardModel>[]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 2;
      },
    );
    addTearDown(vm.dispose);

    final resumed = await vm.resumeOfflineCaptures();

    expect(resumed, 2);
    expect(resumeCalls, 1);
    expect(fetchCalls, 1);
  });

  test('resumeOfflineCaptures skips timeline reload when no tasks are resumed',
      () async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final vm = TimelineViewModel.forTest(
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return const Ok(<TimelineCardModel>[]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 0;
      },
    );
    addTearDown(vm.dispose);

    final resumed = await vm.resumeOfflineCaptures();

    expect(resumed, 0);
    expect(resumeCalls, 1);
    expect(fetchCalls, 0);
  });

  test('resumeOfflineCaptures ignores overlapping rapid taps', () async {
    final completer = Completer<int>();
    var resumeCalls = 0;
    var fetchCalls = 0;
    final vm = TimelineViewModel.forTest(
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return const Ok(<TimelineCardModel>[]);
      },
      resumeOfflineCaptures: () {
        resumeCalls++;
        return completer.future;
      },
    );
    addTearDown(vm.dispose);

    final first = vm.resumeOfflineCaptures();
    final second = vm.resumeOfflineCaptures();

    expect(await second, 0);
    expect(resumeCalls, 1);

    completer.complete(1);
    expect(await first, 1);
    expect(resumeCalls, 1);
    expect(fetchCalls, 1);
  });

  test('refresh resumes offline captures once when a waiting card is loaded',
      () async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final vm = TimelineViewModel.forTest(
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return const Ok(<TimelineCardModel>[]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 1;
      },
    );
    addTearDown(vm.dispose);

    vm.addCard(
      TimelineCardModel(
        id: '2026/12/14.md#ts_3',
        timestamp: DateTime(2026, 12, 14, 15, 0),
        tags: const [],
        status: 'waiting_for_network',
        uiConfigs: const [
          UiConfig(
            templateId: 'classic_card',
            data: {'content': 'Captura sem internet'},
          ),
        ],
      ),
    );

    await vm.refresh();

    expect(resumeCalls, 1);
    expect(fetchCalls, 1);
  });

  test('refresh does not call resumeOfflineCaptures when no card is waiting',
      () async {
    var resumeCalls = 0;
    var fetchCalls = 0;
    final vm = TimelineViewModel.forTest(
      fetchTimelineCards: ({
        int page = 1,
        int limit = 20,
        List<String>? tags,
        DateTime? dateFrom,
        DateTime? dateTo,
        bool favoritesOnly = false,
      }) async {
        fetchCalls++;
        return const Ok(<TimelineCardModel>[]);
      },
      resumeOfflineCaptures: () async {
        resumeCalls++;
        return 1;
      },
    );
    addTearDown(vm.dispose);

    vm.addCard(
      TimelineCardModel(
        id: '2026/12/14.md#ts_4',
        timestamp: DateTime(2026, 12, 14, 15, 10),
        tags: const [],
        status: 'completed',
        uiConfigs: const [
          UiConfig(
            templateId: 'classic_card',
            data: {'content': 'Captura normal'},
          ),
        ],
      ),
    );

    await vm.refresh();

    expect(resumeCalls, 0);
    expect(fetchCalls, 1);
  });
}
