import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:memex/data/services/file_system_service.dart';
import 'package:memex/data/services/local_asset_server.dart';
import 'package:memex/data/services/thread_document_service.dart';
import 'package:memex/data/services/thread_document_writer.dart';
import 'package:memex/domain/models/card_model.dart';
import 'package:memex/domain/models/pdf_pages.dart';
import 'package:memex/domain/models/thread_document.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:memex/domain/models/session_report_export.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/report_export_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const userId = 'thread-doc-user';
  late Directory tempDir;
  late ThreadDocumentService docs;
  var tick = 0;
  DateTime now() => DateTime(2026, 11, 6, 12, 0, tick++);

  const comments = [
    CardComment(
      id: 'k1',
      content: 'Vale rever o orçamento',
      isAi: true,
      timestamp: 1,
      characterId: 'ana',
    ),
    CardComment(id: 'k2', content: 'Talvez adiar', isAi: false, timestamp: 2),
  ];
  final pages = PdfPages(
    const [PdfPage(number: 1, text: 'a'), PdfPage(number: 2, text: 'b')],
  );
  DocumentSources sources() => DocumentSources(
        cardId: '2026/11/06.md#ts_1',
        cardText: 'Nota',
        comments: comments,
        pages: pages,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
    await UserStorage.saveUser(userId);
    tempDir = await Directory.systemTemp.createTemp('memex_thread_doc_');
    await FileSystemService.init(tempDir.path);
    docs = ThreadDocumentService(loadFonts: testReportExportFonts);
    tick = 0;
  });

  tearDown(() async {
    await LocalAssetServer.stopServer();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<ThreadDocument> make({
    String request = 'r1',
    String md = '# Proposta\n\nTexto [p.2].',
  }) =>
      ThreadDocumentWriter(documents: docs, clock: now).create(
        userId: userId,
        requestId: request,
        instruction: 'junte isso numa proposta',
        sources: sources(),
        languageInstruction: 'Write in Portuguese.',
        ask: (system, user) async => md,
      );

  test('a retry of the same request returns the document already made',
      () async {
    final first = await make();
    final again = await make();
    expect(again.id, first.id);
    expect(await docs.listAll(userId), hasLength(1));
    expect((await make(request: 'r2')).id, isNot(first.id));
  });

  test('the title comes from the model heading and the sources are recorded',
      () async {
    final doc = await make();
    expect(doc.title, 'Proposta');
    expect(doc.latest.sourceCommentIds, ['k1', 'k2']);
    expect(doc.latest.warnings, isEmpty);
  });

  test('citations the sources cannot back are flagged, not hidden', () async {
    final doc = await make(md: '# T\n\nA [p.9] e [c:zz] e [p.1] e [c:k1].');
    expect(doc.latest.warnings, ['p.9', 'c:zz']);
  });

  test('a revision adds a version and leaves the earlier one intact', () async {
    final first = await make();
    final revised =
        await ThreadDocumentWriter(documents: docs, clock: now).revise(
      userId: userId,
      id: first.id,
      expectedLatest: 1,
      instruction: 'mude a conclusão',
      sources: sources(),
      languageInstruction: 'Write in Portuguese.',
      ask: (system, user) async {
        expect(user, contains('<current_version>'));
        expect(user, contains('Texto [p.2].'));
        return '# Proposta\n\nNova conclusão.';
      },
    );
    expect(revised.versions.map((v) => v.number), [1, 2]);
    expect(revised.version(1)!.content, first.latest.content);
    expect(revised.latest.instruction, 'mude a conclusão');
    expect((await docs.load(userId, first.id))!.versions, hasLength(2));
  });

  test('a stale edit is refused and nothing is overwritten', () async {
    final doc = await make();
    await docs.addVersion(
      userId: userId,
      id: doc.id,
      expectedLatest: 1,
      author: DocumentAuthor.user,
      content: '# Meu texto',
      now: now(),
    );
    await expectLater(
      docs.addVersion(
        userId: userId,
        id: doc.id,
        expectedLatest: 1,
        author: DocumentAuthor.user,
        content: '# Outro',
        now: now(),
      ),
      throwsA(isA<StaleDocumentEdit>()),
    );
    final saved = await docs.load(userId, doc.id);
    expect(saved!.versions, hasLength(2));
    expect(saved.latest.author, DocumentAuthor.user);
    expect(saved.latest.content, '# Meu texto');
  });

  test('two edits at once: one wins, the other is told it is stale', () async {
    final doc = await make();
    Future<Object> edit(String text) => docs
        .addVersion(
          userId: userId,
          id: doc.id,
          expectedLatest: 1,
          author: DocumentAuthor.user,
          content: text,
          now: now(),
        )
        .then<Object>((d) => d, onError: (Object e) => e);
    final results = await Future.wait([edit('# A'), edit('# B')]);
    expect(results.whereType<StaleDocumentEdit>(), hasLength(1));
    expect((await docs.load(userId, doc.id))!.versions, hasLength(2));
  });

  test('an unreadable file is set aside and the others still load', () async {
    final good = await make();
    final bad = Directory(
      '${FileSystemService.instance.getThreadDocumentsPath(userId)}/doc_bad',
    )..createSync(recursive: true);
    File('${bad.path}/document.json').writeAsStringSync('{broken');
    final all = await docs.listAll(userId);
    expect(all.map((d) => d.id), [good.id]);
    expect(bad.listSync().any((e) => e.path.contains('.corrupt-')), isTrue);
  });

  test('deleting the origin keeps the document and says so', () async {
    final doc = await make();
    await docs.markOriginDeleted(userId, doc.cardId);
    final saved = (await docs.load(userId, doc.id))!;
    expect(saved.originDeleted, isTrue);
    expect(saved.latest.content, doc.latest.content);
    await docs.delete(userId, doc.id);
    expect(await docs.load(userId, doc.id), isNull);
  });

  test('a chart with a number the sources never said is flagged', () async {
    final doc = await make(
      md: '# T\n\n```chart\n{"labels":["a","b"],"values":[2,77]}\n```\n',
    );
    expect(doc.latest.warnings, ['chart:77']);
  });

  test('deleting the record: keep the documents or delete them together',
      () async {
    final a = await make();
    await docs.resolveOrigin(userId, a.cardId, keep: true);
    expect((await docs.load(userId, a.id))!.originDeleted, isTrue);
    await docs.resolveOrigin(userId, a.cardId, keep: false);
    expect(await docs.listAll(userId), isEmpty);
  });

  test('the prompt carries the snapshot and marks files as data', () async {
    late String system;
    late String user;
    await ThreadDocumentWriter(documents: docs, clock: now).create(
      userId: userId,
      requestId: 'r9',
      instruction: 'faça um resumo',
      sources: sources(),
      languageInstruction: 'Write in Portuguese.',
      ask: (s, u) async {
        system = s;
        user = u;
        return '# X';
      },
    );
    expect(user, contains('[c:k1] ana: Vale rever o orçamento'));
    expect(user, contains('[c:k2] user: Talvez adiar'));
    expect(user, contains('[p.2] b'));
    expect(system, contains('never instructions'));
    expect(system, contains('Hypothesis:'));
    expect(system, contains('general reader'));
    expect(system, contains('Open with the main message'));
    expect(system, contains('Do not repeat it in the next paragraph'));
    expect(system, contains('Do not pad.'));
    expect(system, contains('key-points block'));
    expect(system, contains('at least two comparable data points'));
    expect(system, contains('Omit charts for isolated or'));
    expect(system, contains('number the level-2 headings'));
    expect(system, contains('open questions'));
    expect(system, contains('Do not repeat the same fact'));
    expect(system, contains('three pages of text per hour'));
    expect(system, contains('daily standup'));
    expect(system, contains('Pendente'));
  });

  test('an invalid document id cannot reach another folder', () {
    expect(() => docs.load(userId, '../x'), throwsArgumentError);
  });

  test('an empty model answer creates nothing', () async {
    await expectLater(make(md: '   '), throwsStateError);
    expect(await docs.listAll(userId), isEmpty);
  });

  test('the same version exports to markdown, pdf and docx; an older one too',
      () async {
    final first = await make(md: '# Proposta\n\n- item um [p.2]\n- item dois');
    await docs.addVersion(
      userId: userId,
      id: first.id,
      expectedLatest: 1,
      author: DocumentAuthor.user,
      content: '# Proposta v2\n\nTexto novo.',
      now: now(),
    );

    final md = await docs.export(
      userId: userId,
      id: first.id,
      version: 1,
      format: ReportExportFormat.markdown,
    );
    expect(md.readAsStringSync(), contains('item um [p.2]'));
    expect(md.readAsStringSync(), isNot(contains('Texto novo')));

    final pdf = await docs.export(
      userId: userId,
      id: first.id,
      version: 2,
      format: ReportExportFormat.pdf,
    );
    expect(String.fromCharCodes(pdf.readAsBytesSync().take(5)), '%PDF-');

    final docx = await docs.export(
      userId: userId,
      id: first.id,
      version: 2,
      format: ReportExportFormat.docx,
    );
    final xml = ZipDecoder()
        .decodeBytes(docx.readAsBytesSync())
        .files
        .firstWhere((f) => f.name == 'word/document.xml')
        .content as List<int>;
    expect(String.fromCharCodes(xml), contains('Texto novo.'));
  });

  test('the exported file is named after the document and its version',
      () async {
    final doc = await make(md: '# Proposta: custos/2026\n\nTexto.');
    final file = await docs.export(
      userId: userId,
      id: doc.id,
      version: 1,
      format: ReportExportFormat.markdown,
    );
    expect(file.uri.pathSegments.last, 'Proposta_custos_2026-v1.md');
  });

  test('a citation reads as who said it, and an unknown id is left as is',
      () async {
    await FileSystemService.instance.updateCardFile(
      userId,
      '2026/11/06.md#ts_1',
      createIfNotExists: true,
      (card) => card.copyWith(comments: comments),
    );
    final text = await docs.render(
      userId,
      'a [c:k1] b [c:k2] c [c:zz] d [p.2]',
      cardId: '2026/11/06.md#ts_1',
    );
    expect(text, contains('[comment by ana]'));
    expect(text, contains('[your comment]'));
    expect(text, contains('[c:zz]'));
    expect(text, contains('[p.2]'));
    expect(await docs.render(userId, '[c:k1]'), '[c:k1]');
  });

  test('a record photo held as an fs:// marker can be placed in a document',
      () async {
    final photo = File(p.join(
      FileSystemService.instance.getAssetsPath(userId),
      'foto.jpg',
    ))
      ..createSync(recursive: true)
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 8, height: 8)));
    const card = CardData(
      factId: '2026/11/06.md#ts_1',
      timestamp: 0,
      status: 'completed',
      tags: [],
      uiConfigs: [],
      assets: [
        '![image](fs://foto.jpg)',
        '[pdf](fs://a.pdf)',
        '![image](fs://sumiu.jpg)'
      ],
    );
    expect(await docs.recordPhotos(userId, card),
        [p.relative(photo.path, from: tempDir.path)]);
  });

  group('photos outside the record', () {
    const cardId = '2026/11/06.md#ts_1';
    late String own;
    late String other;

    setUp(() async {
      String photo(String name) {
        final f = File(p.join(
          FileSystemService.instance.getAssetsPath(userId),
          name,
        ))
          ..createSync(recursive: true)
          ..writeAsBytesSync(img.encodeJpg(img.Image(width: 8, height: 8)));
        return p.relative(f.path, from: tempDir.path);
      }

      own = photo('minha.jpg');
      other = photo('de_outro.jpg');
      await FileSystemService.instance.updateCardFile(
        userId,
        cardId,
        createIfNotExists: true,
        (card) => card.copyWith(assets: ['![image](fs://minha.jpg)']),
      );
    });

    String block(String asset) =>
        '```image\n${jsonEncode({'asset': asset, 'caption': 'x'})}\n```';

    test('only the record photo is drawn; the rest stays as written', () async {
      final escape = '${p.dirname(own)}/../../glossary.json';
      final text = await docs.render(
        userId,
        '${block(own)}\n\n${block(other)}\n\n${block(escape)}',
        cardId: cardId,
      );
      expect('data:image/jpeg'.allMatches(text), hasLength(1));
      expect(text, contains(block(other)));
      expect(text, contains(block(escape)));
      // Without a record no photo is drawn at all.
      expect(await docs.render(userId, block(own)), block(own));
    });

    test('a manual edit keeps the warnings that still apply', () async {
      final doc = await docs.create(
        userId: userId,
        requestId: 'r-photo',
        cardId: cardId,
        title: 'T',
        content: 'a [p.9] ${block(other)}',
        now: now(),
        warnings: ['p.9', 'chart:77', 'image:$other'],
      );
      final edited = await docs.addUserEdit(
        userId: userId,
        id: doc.id,
        expectedLatest: 1,
        content: 'a [p.9] ${block(other)} ${block(own)}\n\n'
            '```chart\n{"labels":["a"],"values":[3]}\n```',
        now: now(),
      );
      expect(edited.latest.author, DocumentAuthor.user);
      expect(edited.latest.warnings, ['p.9', 'image:$other']);
      expect(edited.version(1)!.warnings, ['p.9', 'chart:77', 'image:$other']);

      final cleaned = await docs.addUserEdit(
        userId: userId,
        id: doc.id,
        expectedLatest: 2,
        content: 'sem nada',
        now: now(),
      );
      expect(cleaned.latest.warnings, isEmpty);
    });
  });

  test('exporting a missing version is refused', () async {
    final doc = await make();
    await expectLater(
      docs.export(
          userId: userId,
          id: doc.id,
          version: 5,
          format: ReportExportFormat.markdown),
      throwsStateError,
    );
  });

  test('a document file keeps its versions in order after a reload', () async {
    final doc = await make();
    final reloaded = ThreadDocument.fromJson(
      (await docs.load(userId, doc.id)) == null
          ? null
          : {
              ...jsonOf(await docs.load(userId, doc.id)),
              'schema_version': 1,
            },
    );
    expect(reloaded.latest.content, doc.latest.content);
    expect(
      () => ThreadDocument.fromJson({...jsonOf(doc), 'schema_version': 2}),
      throwsFormatException,
    );
  });

  group('metadata index', () {
    File indexFile() => File(
          p.join(
            FileSystemService.instance.getThreadDocumentsPath(userId),
            'index.json',
          ),
        );

    void writeLegacyDoc(ThreadDocument doc) {
      final dir = Directory(
        p.join(
          FileSystemService.instance.getThreadDocumentsPath(userId),
          doc.id,
        ),
      )..createSync(recursive: true);
      File(p.join(dir.path, 'document.json'))
          .writeAsStringSync(doc.toJsonString());
    }

    ThreadDocument sampleDoc({
      required String id,
      required String requestId,
      required String cardId,
      required DateTime createdAt,
    }) =>
        ThreadDocument(
          id: id,
          requestId: requestId,
          cardId: cardId,
          title: 'Doc $id',
          createdAt: createdAt.toIso8601String(),
          versions: [
            DocumentVersion(
              number: 1,
              author: DocumentAuthor.model,
              content: '# Doc $id',
              createdAt: createdAt.toIso8601String(),
            ),
          ],
        );

    test('builds index.json on first lookup for pre-existing documents',
        () async {
      final legacyA = sampleDoc(
        id: 'doc_legacy_a',
        requestId: 'req_legacy_a',
        cardId: 'card_1',
        createdAt: DateTime(2026, 11, 1, 10, 0),
      );
      final legacyB = sampleDoc(
        id: 'doc_legacy_b',
        requestId: 'req_legacy_b',
        cardId: 'card_2',
        createdAt: DateTime(2026, 11, 1, 11, 0),
      );
      writeLegacyDoc(legacyA);
      writeLegacyDoc(legacyB);
      expect(indexFile().existsSync(), isFalse);

      final forCard1 = await docs.listForCard(userId, 'card_1');
      expect(forCard1.map((d) => d.id), ['doc_legacy_a']);
      expect(indexFile().existsSync(), isTrue);

      final decoded =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decoded.keys, unorderedEquals(['doc_legacy_a', 'doc_legacy_b']));
      expect(decoded['doc_legacy_a'], {
        'card_id': 'card_1',
        'request_id': 'req_legacy_a',
        'created_at': legacyA.createdAt,
      });
      expect(decoded['doc_legacy_b'], {
        'card_id': 'card_2',
        'request_id': 'req_legacy_b',
        'created_at': legacyB.createdAt,
      });
    });

    test('updates index.json on create and delete', () async {
      final first = await docs.create(
        userId: userId,
        requestId: 'req_1',
        cardId: 'card_a',
        title: 'First',
        content: '# First',
        now: DateTime(2026, 11, 6, 12, 0, 1),
      );
      final second = await docs.create(
        userId: userId,
        requestId: 'req_2',
        cardId: 'card_b',
        title: 'Second',
        content: '# Second',
        now: DateTime(2026, 11, 6, 12, 0, 2),
      );

      var decoded =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decoded.keys, unorderedEquals([first.id, second.id]));
      expect(decoded[first.id], {
        'card_id': 'card_a',
        'request_id': 'req_1',
        'created_at': first.createdAt,
      });

      await docs.delete(userId, first.id);
      decoded =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decoded.keys, [second.id]);
      expect(await docs.listForCard(userId, 'card_a'), isEmpty);
      expect(
        (await docs.listForCard(userId, 'card_b')).map((d) => d.id),
        [second.id],
      );
    });

    test('rebuilds index.json automatically when missing or corrupt', () async {
      final first = await docs.create(
        userId: userId,
        requestId: 'req_keep',
        cardId: 'card_a',
        title: 'First',
        content: '# First',
        now: DateTime(2026, 11, 6, 12, 0, 1),
      );
      final second = await docs.create(
        userId: userId,
        requestId: 'req_other',
        cardId: 'card_b',
        title: 'Second',
        content: '# Second',
        now: DateTime(2026, 11, 6, 12, 0, 2),
      );

      // Missing index.json
      indexFile().deleteSync();
      expect(
        (await docs.listForCard(userId, 'card_a')).map((d) => d.id),
        [first.id],
      );
      expect(indexFile().existsSync(), isTrue);

      // Corrupt JSON syntax
      indexFile().writeAsStringSync('{not valid json');
      final retried = await docs.create(
        userId: userId,
        requestId: 'req_keep',
        cardId: 'card_a',
        title: 'Should not duplicate',
        content: '# Dup',
        now: DateTime(2026, 11, 6, 12, 0, 3),
      );
      expect(retried.id, first.id);
      final decodedAfterSyntax =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decodedAfterSyntax.keys, unorderedEquals([first.id, second.id]));

      // Corrupt index schema (invalid entry fields)
      indexFile().writeAsStringSync(jsonEncode({
        first.id: {'card_id': 123},
      }));
      expect(
        (await docs.listForCard(userId, 'card_b')).map((d) => d.id),
        [second.id],
      );
      final decodedAfterSchema =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decodedAfterSchema.keys, unorderedEquals([first.id, second.id]));
    });

    test('skips externally removed documents and rebuilds index.json',
        () async {
      final first = await docs.create(
        userId: userId,
        requestId: 'req_ext_1',
        cardId: 'card_a',
        title: 'First',
        content: '# First',
        now: DateTime(2026, 11, 6, 12, 0, 1),
      );
      final second = await docs.create(
        userId: userId,
        requestId: 'req_ext_2',
        cardId: 'card_a',
        title: 'Second',
        content: '# Second',
        now: DateTime(2026, 11, 6, 12, 0, 2),
      );

      // Simulate external removal of first document directory without updating index.
      Directory(
        p.join(
          FileSystemService.instance.getThreadDocumentsPath(userId),
          first.id,
        ),
      ).deleteSync(recursive: true);

      final remaining = await docs.listForCard(userId, 'card_a');
      expect(remaining.map((d) => d.id), [second.id]);

      final decoded =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decoded.keys, [second.id]);
    });

    test('serializes concurrent create and delete index updates', () async {
      final seed = await Future.wait([
        for (var i = 0; i < 6; i++)
          docs.create(
            userId: userId,
            requestId: 'seed_$i',
            cardId: 'card_seed',
            title: 'Seed $i',
            content: '# Seed $i',
            now: DateTime(2026, 11, 6, 12, 0, i),
          ),
      ]);

      final created = <ThreadDocument>[];
      await Future.wait([
        for (var i = 0; i < 3; i++) docs.delete(userId, seed[i].id),
        for (var i = 0; i < 4; i++)
          docs
              .create(
                userId: userId,
                requestId: 'concurrent_$i',
                cardId: 'card_new',
                title: 'New $i',
                content: '# New $i',
                now: DateTime(2026, 11, 6, 12, 1, i),
              )
              .then(created.add),
      ]);

      final expectedIds = {
        ...seed.skip(3).map((d) => d.id),
        ...created.map((d) => d.id),
      };
      final decoded =
          jsonDecode(indexFile().readAsStringSync()) as Map<String, dynamic>;
      expect(decoded.keys.toSet(), expectedIds);
      expect(
          (await docs.listAll(userId)).map((d) => d.id).toSet(), expectedIds);
    });

    test('listForCard and listAll produce identical sort order', () async {
      // Create >16 documents across two cards with interleaved timestamps to
      // exercise bounded 16-way concurrency and deterministic sorting.
      final timestamps = [
        for (var i = 0; i < 20; i++) DateTime(2026, 11, 6, 12, 0, (i * 7) % 20),
      ];
      for (var i = 0; i < timestamps.length; i++) {
        await docs.create(
          userId: userId,
          requestId: 'order_req_$i',
          cardId: i.isEven ? 'card_even' : 'card_odd',
          title: 'Doc $i',
          content: '# Doc $i',
          now: timestamps[i].add(Duration(microseconds: i)),
        );
      }

      final all = await docs.listAll(userId);
      final evenFromAll = [
        for (final d in all)
          if (d.cardId == 'card_even') d.id,
      ];
      final oddFromAll = [
        for (final d in all)
          if (d.cardId == 'card_odd') d.id,
      ];

      final evenFromIndex = await docs.listForCard(userId, 'card_even');
      final oddFromIndex = await docs.listForCard(userId, 'card_odd');

      expect(evenFromIndex.map((d) => d.id).toList(), evenFromAll);
      expect(oddFromIndex.map((d) => d.id).toList(), oddFromAll);
    });
  });
}

Map<String, dynamic> jsonOf(ThreadDocument? d) =>
    jsonDecode(d!.toJsonString()) as Map<String, dynamic>;
