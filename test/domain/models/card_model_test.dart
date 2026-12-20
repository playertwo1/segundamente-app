import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/domain/models/timeline_card_model.dart';
import 'package:memex/domain/models/todo_proposal.dart';

void main() {
  test('CardComment preserves a Todo proposal in its additive JSON field', () {
    final comment = CardComment(
      id: 'comment-1',
      content: 'Posso deixar isso como tarefa para você revisar.',
      isAi: true,
      timestamp: 1,
      todoProposal: TodoProposal(
        id: 'proposal-1',
        title: 'Enviar relatório',
        dateState: TodoProposalDateState.ambiguous,
        datePhrase: 'sexta',
        timeState: TodoProposalTimeState.unspecified,
      ),
    );

    final restored = CardComment.fromJson(comment.toJson());

    expect(restored.todoProposal?.id, 'proposal-1');
    expect(restored.todoProposal?.datePhrase, 'sexta');
    expect(restored.content, comment.content);
  });

  test('ignores a malformed proposal field without rejecting old comments', () {
    final comment = CardComment.fromJson({
      'id': 'legacy-comment',
      'content': 'Comentário existente',
      'is_ai': true,
      'timestamp': 1,
      'todo_proposal': {'id': 'incompleto'},
    });

    expect(comment.todoProposal, isNull);
    expect(comment.content, 'Comentário existente');
  });

  test('ignores proposal maps with non-string keys in stored comments', () {
    final cardComment = CardComment.fromJson({
      'id': 'legacy-comment',
      'content': 'Comentário existente',
      'is_ai': true,
      'timestamp': 1,
      'todo_proposal': {1: 'malformada'},
    });
    final detailComment = Comment.fromJson({
      'id': 'legacy-comment',
      'content': 'Comentário existente',
      'is_ai': true,
      'timestamp': 1,
      'todo_proposal': {1: 'malformada'},
    });

    expect(cardComment.todoProposal, isNull);
    expect(detailComment.todoProposal, isNull);
  });

  test('card detail comments retain an attached Todo proposal', () {
    final comment = Comment.fromJson({
      'id': 'comment-2',
      'content': 'Quer que eu coloque isso na lista?',
      'is_ai': true,
      'timestamp': 2,
      'todo_proposal': {
        'id': 'proposal-2',
        'title': 'Enviar relatório',
        'date_state': 'unspecified',
        'time_state': 'unspecified',
      },
    });

    expect(comment.todoProposal?.id, 'proposal-2');
    expect(comment.todoProposal?.dateState, TodoProposalDateState.unspecified);
  });

  group('isFavorite serialization and backward compatibility', () {
    test('CardData defaults isFavorite to false when omitted in legacy JSON',
        () {
      final legacy = CardData.fromJson({
        'fact_id': '2026/11/05.md#ts_1',
        'timestamp': 1762300000,
        'status': 'completed',
        'tags': ['diario'],
        'ui_configs': const [],
      });

      expect(legacy.isFavorite, isFalse);
      expect(legacy.toJson().containsKey('is_favorite'), isFalse);

      final favorited = legacy.copyWith(isFavorite: true);
      final encoded = favorited.toJson();
      expect(encoded['is_favorite'], isTrue);
      expect(CardData.fromJson(encoded).isFavorite, isTrue);
    });

    test('TimelineCardModel round-trips is_favorite and defaults to false', () {
      final legacy = TimelineCardModel.fromJson({
        'id': '2026/11/05.md#ts_2',
        'timestamp': 1762300000,
        'tags': ['diario'],
        'status': 'completed',
        'ui_configs': const [],
      });
      expect(legacy.isFavorite, isFalse);
      expect(legacy.toJson()['is_favorite'], isFalse);

      final fav = legacy.copyWith(isFavorite: true);
      final json = fav.toJson();
      expect(json['is_favorite'], isTrue);
      expect(TimelineCardModel.fromJson(json).isFavorite, isTrue);
    });

    test('CardDetailModel defaults is_favorite to false and parses true', () {
      final legacy = CardDetailModel.fromJson({
        'id': '2026/11/05.md#ts_3',
        'title': 'Nota antiga',
        'timestamp': 1762300000,
      });
      expect(legacy.isFavorite, isFalse);

      final fav = CardDetailModel.fromJson({
        'id': '2026/11/05.md#ts_3',
        'title': 'Nota favorita',
        'timestamp': 1762300000,
        'is_favorite': true,
      });
      expect(fav.isFavorite, isTrue);
      expect(fav.copyWith(isFavorite: false).isFavorite, isFalse);
    });
  });
}
