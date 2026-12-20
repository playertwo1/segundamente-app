import 'package:flutter_test/flutter_test.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/domain/models/tag_model.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/ui/timeline/view_models/timeline_viewmodel.dart';
import 'package:memex/utils/result.dart';

void main() {
  group('timeline card idempotency helpers', () {
    test('upsert inserts a new local card at the top', () {
      final existing = [
        _card('2026/05/18.md#ts_1', title: 'older'),
        _card('2026/05/18.md#ts_2', title: 'oldest'),
      ];

      final result = upsertTimelineCardById(
        existing,
        _card('2026/05/18.md#ts_3', title: 'new'),
      );

      expect(result.map((card) => card.id), [
        '2026/05/18.md#ts_3',
        '2026/05/18.md#ts_1',
        '2026/05/18.md#ts_2',
      ]);
    });

    test(
      'upsert replaces a duplicate local submission instead of appending',
      () {
        final existing = [
          _card(
            '2026/05/18.md#ts_1',
            title: 'stale processing copy',
            status: 'processing',
          ),
          _card('2026/05/18.md#ts_0', title: 'older'),
        ];

        final result = upsertTimelineCardById(
          existing,
          _card(
            '2026/05/18.md#ts_1',
            title: 'fresh processing copy',
            status: 'processing',
          ),
        );

        expect(result, hasLength(2));
        expect(result.first.id, '2026/05/18.md#ts_1');
        expect(result.first.title, 'fresh processing copy');
        expect(
          result.where((card) => card.id == '2026/05/18.md#ts_1'),
          hasLength(1),
        );
      },
    );

    test(
      'update collapses duplicate processing copies in their first position',
      () {
        final existing = [
          _card('2026/05/18.md#ts_0', title: 'newer neighbor'),
          _card(
            '2026/05/18.md#ts_1',
            title: 'processing copy A',
            status: 'processing',
          ),
          _card(
            '2026/05/18.md#ts_1',
            title: 'processing copy B',
            status: 'processing',
          ),
          _card('2026/05/18.md#ts_2', title: 'older neighbor'),
        ];

        final result = replaceTimelineCardById(
          existing,
          _card(
            '2026/05/18.md#ts_1',
            title: 'completed result',
            status: 'completed',
          ),
        );

        expect(result.map((card) => card.title), [
          'newer neighbor',
          'completed result',
          'older neighbor',
        ]);
        expect(
          result.where((card) => card.id == '2026/05/18.md#ts_1'),
          hasLength(1),
        );
      },
    );

    test('update leaves unloaded cards out of the current filtered list', () {
      final existing = [_card('2026/05/18.md#ts_0', title: 'visible card')];

      final result = replaceTimelineCardById(
        existing,
        _card('2026/05/18.md#ts_9', title: 'hidden card'),
      );

      expect(result, same(existing));
      expect(result.map((card) => card.title), ['visible card']);
    });

    test(
      'dedupe keeps the already loaded page copy across pagination overlap',
      () {
        final result = dedupeTimelineCardsById([
          _card('2026/05/18.md#ts_3', title: 'top'),
          _card('2026/05/18.md#ts_2', title: 'page one boundary'),
          _card('2026/05/18.md#ts_2', title: 'page two duplicate'),
          _card('2026/05/18.md#ts_1', title: 'older'),
        ]);

        expect(result.map((card) => card.title), [
          'top',
          'page one boundary',
          'older',
        ]);
        expect(
          result.where((card) => card.id == '2026/05/18.md#ts_2'),
          hasLength(1),
        );
      },
    );

    test('preparation drops legacy schedule briefing cards', () {
      final result = prepareTimelineCards([
        _card('2026/05/18.md#ts_1', title: 'normal card'),
        TimelineCardModel(
          id: '_system/schedule_briefing',
          timestamp: DateTime(2026, 5, 18, 13),
          tags: const [],
          status: 'completed',
          title: 'Legacy schedule',
          uiConfigs: const [],
        ),
        TimelineCardModel(
          id: 'legacy-schedule-copy',
          timestamp: DateTime(2026, 5, 18, 12),
          tags: const [],
          status: 'completed',
          title: 'Legacy schedule template',
          uiConfigs: const [
            UiConfig(templateId: 'schedule_briefing', data: {}),
          ],
        ),
      ]);

      expect(result.map((card) => card.id), ['2026/05/18.md#ts_1']);
    });

    test('add ignores a retired schedule briefing event card', () {
      final viewModel = TimelineViewModel.forTest();
      addTearDown(viewModel.dispose);

      viewModel.addCard(
        TimelineCardModel(
          id: '_system/schedule_briefing',
          timestamp: DateTime(2026, 5, 18, 13),
          tags: const [],
          status: 'completed',
          title: 'Legacy schedule',
          uiConfigs: const [],
        ),
      );

      expect(viewModel.cards, isEmpty);
    });

    test('update removes a card that becomes a retired schedule briefing', () {
      final viewModel = TimelineViewModel.forTest();
      addTearDown(viewModel.dispose);
      viewModel.addCard(
        _card('legacy-schedule-copy', title: 'Previously visible'),
      );

      viewModel.updateCard(
        TimelineCardModel(
          id: 'legacy-schedule-copy',
          timestamp: DateTime(2026, 5, 18, 13),
          tags: const [],
          status: 'completed',
          title: 'Legacy schedule',
          uiConfigs: const [
            UiConfig(templateId: 'schedule_briefing', data: {}),
          ],
        ),
      );

      expect(viewModel.cards, isEmpty);
    });

    test(
      'card removed event clears an emitted processing placeholder',
      () async {
        final viewModel = TimelineViewModel.forTest()..init();
        addTearDown(viewModel.dispose);
        viewModel.addCard(
          _card(
            '2026/05/18.md#ts_10',
            title: 'Processing',
            status: 'processing',
          ),
        );

        EventBusService.instance.emitEvent(
          CardRemovedMessage(id: '2026/05/18.md#ts_10'),
        );
        await Future<void>.delayed(Duration.zero);

        expect(viewModel.cards, isEmpty);
      },
    );
  });

  group('timeline tag refresh', () {
    test('sameTimelineTags compares name icon and type', () {
      expect(
        sameTimelineTags(
          [TagModel(name: 'Work', icon: '💼', iconType: TagIconType.emoji)],
          [TagModel(name: 'Work', icon: '💼', iconType: TagIconType.emoji)],
        ),
        isTrue,
      );
      expect(
        sameTimelineTags([TagModel(name: 'Work')], [TagModel(name: 'Life')]),
        isFalse,
      );
    });

    test('fetchTags does not notify when the tag list is unchanged', () async {
      var fetches = 0;
      final viewModel = TimelineViewModel.forTest(
        fetchTags: () async {
          fetches += 1;
          return Ok([TagModel(name: 'Work')]);
        },
      );
      addTearDown(viewModel.dispose);

      var notifications = 0;
      viewModel.addListener(() => notifications += 1);

      await viewModel.fetchTags();
      expect(fetches, 1);
      expect(notifications, 1);
      expect(viewModel.tags.single.name, 'Work');

      await viewModel.fetchTags();
      expect(fetches, 2);
      expect(notifications, 1);
    });
  });

  group('favorites filter and optimistic toggle', () {
    test(
        'setFavoritesOnly passes favoritesOnly=true and setActiveFilter clears it',
        () async {
      final calls = <({List<String>? tags, bool favoritesOnly})>[];
      final viewModel = TimelineViewModel.forTest(
        fetchTimelineCards: ({
          int page = 1,
          int limit = TimelineViewModel.pageLimit,
          List<String>? tags,
          DateTime? dateFrom,
          DateTime? dateTo,
          bool favoritesOnly = false,
        }) async {
          calls.add((tags: tags, favoritesOnly: favoritesOnly));
          return Ok([
            _card('c1', title: 'Favorited', isFavorite: true),
          ]);
        },
      );
      addTearDown(viewModel.dispose);

      viewModel.setFavoritesOnly(true);
      expect(viewModel.favoritesOnly, isTrue);
      expect(viewModel.activeFilter, 'all');

      await viewModel.loadCards(refresh: true);
      expect(calls.last.favoritesOnly, isTrue);
      expect(calls.last.tags, isNull);
      expect(viewModel.cards.single.isFavorite, isTrue);

      viewModel.setActiveFilter('all');
      expect(viewModel.favoritesOnly, isFalse);
      await viewModel.loadCards(refresh: true);
      expect(calls.last.favoritesOnly, isFalse);
    });

    test('toggleFavorite updates card optimistically and rolls back on error',
        () async {
      var shouldFail = false;
      final viewModel = TimelineViewModel.forTest(
        toggleCardFavorite: (cardId) async {
          if (shouldFail) {
            return Error(Exception('disk error'));
          }
          return const Ok(true);
        },
      );
      addTearDown(viewModel.dispose);

      viewModel.cards = [_card('c1', title: 'Entry', isFavorite: false)];

      final okResult = await viewModel.toggleFavorite('c1');
      expect(okResult.isOk, isTrue);
      expect(viewModel.cards.single.isFavorite, isTrue);

      shouldFail = true;
      final errResult = await viewModel.toggleFavorite('c1');
      expect(errResult.isError, isTrue);
      expect(viewModel.cards.single.isFavorite, isTrue);
    });

    test(
        'toggleFavorite removes card from Favorites view when unfavorited and restores on error',
        () async {
      var shouldFail = false;
      final viewModel = TimelineViewModel.forTest(
        toggleCardFavorite: (cardId) async {
          if (shouldFail) {
            return Error(Exception('write failed'));
          }
          return const Ok(false);
        },
      );
      addTearDown(viewModel.dispose);

      viewModel.setFavoritesOnly(true);
      viewModel.cards = [_card('c1', title: 'Fav entry', isFavorite: true)];

      shouldFail = true;
      await viewModel.toggleFavorite('c1');
      expect(viewModel.cards.map((c) => c.id), ['c1']);

      shouldFail = false;
      await viewModel.toggleFavorite('c1');
      expect(viewModel.cards, isEmpty);
    });

    test(
        'cardUpdated event with isFavorite=false removes card from Favorites view',
        () async {
      final viewModel = TimelineViewModel.forTest()..init();
      addTearDown(viewModel.dispose);

      viewModel.setFavoritesOnly(true);
      viewModel.cards = [
        _card('2026/05/18.md#ts_11', title: 'Fav', isFavorite: true),
      ];

      EventBusService.instance.emitEvent(
        CardUpdatedMessage(
          id: '2026/05/18.md#ts_11',
          html: '',
          timestamp: 1762300000,
          tags: const [],
          status: 'completed',
          title: 'Fav',
          uiConfigs: const [],
          isFavorite: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(viewModel.cards, isEmpty);
    });
  });
}

TimelineCardModel _card(
  String id, {
  required String title,
  String status = 'completed',
  bool isFavorite = false,
}) {
  return TimelineCardModel(
    id: id,
    timestamp: DateTime(2026, 5, 18, 12),
    tags: const [],
    status: status,
    title: title,
    isFavorite: isFavorite,
    uiConfigs: [
      UiConfig(templateId: 'classic_card', data: {'content': title}),
    ],
  );
}
