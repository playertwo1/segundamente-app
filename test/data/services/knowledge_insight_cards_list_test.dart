import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:memex/data/services/file_system_service.dart';
import 'package:path/path.dart' as p;

void main() {
  const userId = 'insight-cards-list-user';
  late Directory tempDir;
  late FileSystemService fs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('memex_insight_cards_');
    fs = FileSystemService.detached(dataRoot: tempDir.path);
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<Directory> ensureCardsDir() async {
    final dir = Directory(fs.getKnowledgeInsightsCardsPath(userId));
    await dir.create(recursive: true);
    return dir;
  }

  Future<File> writeRawCard(String fileName, String content) async {
    final dir = await ensureCardsDir();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsString(content);
    return file;
  }

  test('returns empty list when cards directory does not exist', () async {
    final cards = await fs.listKnowledgeInsightCards(userId);
    expect(cards, isEmpty);
  });

  test('returns empty list when cards directory is empty or has no yaml files',
      () async {
    final dir = await ensureCardsDir();
    await File(p.join(dir.path, 'notes.txt')).writeAsString('ignore me');
    await Directory(p.join(dir.path, 'nested')).create();

    final cards = await fs.listKnowledgeInsightCards(userId);
    expect(cards, isEmpty);
  });

  test('hydrates default id and pinned fields while preserving explicit values',
      () async {
    await writeRawCard(
      'sleep_pattern.yaml',
      '''
title: Sleep Pattern
template_id: trend_card
tags:
  - health
  - sleep
data:
  score: 88
''',
    );
    await writeRawCard(
      'pinned_card.yaml',
      '''
id: custom-insight-id
title: Focus Routine
pinned: true
sort_order: 3
''',
    );
    await writeRawCard('empty_card.yaml', '   \n# only comments\n');
    await writeRawCard('readme.md', '# not a card');

    final cards = await fs.listKnowledgeInsightCards(userId);
    expect(cards, hasLength(2));

    final byId = {for (final c in cards) c['id'] as String: c};
    expect(byId.keys, containsAll(['sleep_pattern', 'custom-insight-id']));

    final defaultCard = byId['sleep_pattern']!;
    expect(defaultCard['id'], 'sleep_pattern');
    expect(defaultCard['pinned'], isFalse);
    expect(defaultCard['title'], 'Sleep Pattern');
    expect(defaultCard['tags'], ['health', 'sleep']);
    expect((defaultCard['data'] as Map)['score'], 88);

    final explicitCard = byId['custom-insight-id']!;
    expect(explicitCard['pinned'], isTrue);
    expect(explicitCard['sort_order'], 3);
  });

  test('skips corrupt and non-map yaml files and logs warnings on main isolate',
      () async {
    final warnings = <LogRecord>[];
    final sub = Logger('FileSystemService').onRecord.listen((record) {
      if (record.level == Level.WARNING) {
        warnings.add(record);
      }
    });
    addTearDown(sub.cancel);

    await writeRawCard('valid_one.yaml', 'title: Valid One\n');
    await writeRawCard('corrupt.yaml', 'title: [unclosed\n  - bad: : yaml');
    await writeRawCard('non_map.yaml', '- just\n- a\n- list\n');
    await writeRawCard('valid_two.yaml', 'title: Valid Two\npinned: true\n');

    final cards = await fs.listKnowledgeInsightCards(userId);
    expect(cards.map((c) => c['id']).toSet(), {'valid_one', 'valid_two'});
    expect(warnings.length, greaterThanOrEqualTo(2));
    expect(
      warnings.any((w) => w.message.contains('corrupt.yaml')),
      isTrue,
    );
    expect(
      warnings.any((w) => w.message.contains('non_map.yaml')),
      isTrue,
    );
  });

  test('skips unreadable missing targets (PathNotFoundException) cleanly',
      () async {
    final dir = await ensureCardsDir();
    await writeRawCard('good_card.yaml', 'title: Good Card\n');

    // A broken symlink is listed by listDirectory but throws PathNotFoundException
    // when readAsString is called without a prior exists() check.
    final brokenLink = Link(p.join(dir.path, 'deleted_concurrently.yaml'));
    await brokenLink.create(p.join(dir.path, 'does_not_exist.yaml'));

    final cards = await fs.listKnowledgeInsightCards(userId);
    expect(cards, hasLength(1));
    expect(cards.single['id'], 'good_card');
    expect(cards.single['pinned'], isFalse);
  });

  test('handles batches below and above the Isolate.run threshold consistently',
      () async {
    final warnings = <LogRecord>[];
    final sub = Logger('FileSystemService').onRecord.listen((record) {
      if (record.level == Level.WARNING) {
        warnings.add(record);
      }
    });
    addTearDown(sub.cancel);

    // Below threshold (5 < 16)
    for (var i = 0; i < 5; i++) {
      await writeRawCard(
        'card_$i.yaml',
        '''
title: Insight $i
tags:
  - tag_$i
''',
      );
    }

    final smallBatch = await fs.listKnowledgeInsightCards(userId);
    expect(smallBatch, hasLength(5));
    for (final card in smallBatch) {
      expect(card['id'], startsWith('card_'));
      expect(card['pinned'], isFalse);
    }

    // Cross above Isolate.run threshold (total 32 valid + 1 corrupt + 1 empty)
    for (var i = 5; i < 32; i++) {
      final hasExplicit = i.isEven;
      await writeRawCard(
        'card_$i.yaml',
        hasExplicit
            ? '''
id: explicit_$i
title: Insight $i
pinned: true
nested:
  count: $i
'''
            : '''
title: Insight $i
nested:
  count: $i
''',
      );
    }
    await writeRawCard('broken_in_isolate.yaml', ':\n  - [broken');
    await writeRawCard('empty_in_isolate.yaml', '');

    final largeBatch = await fs.listKnowledgeInsightCards(userId);
    expect(largeBatch, hasLength(32));

    final byId = {for (final c in largeBatch) c['id'] as String: c};
    expect(byId['card_0']?['pinned'], isFalse);
    expect(byId['explicit_6']?['pinned'], isTrue);
    expect((byId['explicit_6']?['nested'] as Map)['count'], 6);
    expect(byId['card_7']?['pinned'], isFalse);
    expect((byId['card_7']?['nested'] as Map)['count'], 7);
    expect(byId['explicit_30']?['pinned'], isTrue);
    expect(byId['card_31']?['pinned'], isFalse);

    // Warning from inside Isolate.run must be forwarded and logged on main isolate.
    expect(
      warnings.any((w) => w.message.contains('broken_in_isolate.yaml')),
      isTrue,
    );
  });
}
