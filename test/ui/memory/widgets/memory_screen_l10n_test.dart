import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/data/services/user_memory_store.dart';
import 'package:memex/domain/models/user_memory.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/core/widgets/editorial_scaffold.dart';
import 'package:memex/ui/memory/view_models/memory_viewmodel.dart';
import 'package:memex/ui/memory/widgets/memory_screen.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeMemoryRouter implements MemexRouter {
  _FakeMemoryRouter(this.results);

  final List<Result<Map<String, dynamic>>> results;
  int calls = 0;

  @override
  Future<Result<String?>> todoDamagedLegacyFileName() async => const Ok(null);

  @override
  Future<Result<Map<String, dynamic>>> getMemory() async {
    final index = calls < results.length ? calls : results.length - 1;
    calls++;
    return results[index];
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMemoryViewModel extends MemoryViewModel {
  _FakeMemoryViewModel({
    this.data = const {
      'archived_memory': '',
      'recent_buffer': <Map<String, dynamic>>[],
    },
  }) : super(router: MemexRouter());

  final Map<String, dynamic> data;

  @override
  Future<void> loadMemory() async {
    isLoading = false;
    memory = UserMemory.fromJson(data);
    notifyListeners();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(configureBundledGoogleFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  testWidgets('MemoryScreen shows localized title and empty state', (
    tester,
  ) async {
    final vm = _FakeMemoryViewModel();

    await tester.pumpWidget(
      MaterialApp(
        home: MemoryScreen(viewModel: vm),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();

    expect(find.text(UserStorage.l10n.memoryTitle), findsOneWidget);
    expect(find.text(UserStorage.l10n.memoryEmptyBody), findsOneWidget);
    expect(find.byType(EditorialScaffold), findsOneWidget);
  });

  testWidgets('MemoryScreen renders recent memories as open editorial rows', (
    tester,
  ) async {
    final vm = _FakeMemoryViewModel(
      data: {
        'archived_memory': '',
        'recent_buffer': [
          {
            'subject': 'Project',
            'content': 'Reviewed the project plan.',
            'created_at': '2026-01-02T15:04:00.000Z',
          },
        ],
      },
    );

    await tester.pumpWidget(MaterialApp(home: MemoryScreen(viewModel: vm)));
    await tester.pump();

    // Older items carry a subject; it stays with the origin.
    expect(find.textContaining('Project · '), findsOneWidget);
    expect(find.text('Reviewed the project plan.'), findsOneWidget);
    expect(find.byType(EditorialRow), findsOneWidget);
    expect(find.byType(Card), findsNothing);
  });

  testWidgets('MemoryScreen hides raw exception and recovers on retry tap', (
    tester,
  ) async {
    final router = _FakeMemoryRouter([
      Error(Exception('RAW_MEMORY_EXCEPTION')),
      const Ok({
        'archived_memory': '# Profile\n\nRecovered profile.',
        'recent_buffer': <Map<String, dynamic>>[],
      }),
    ]);
    final vm = MemoryViewModel(router: router);

    await tester.pumpWidget(MaterialApp(home: MemoryScreen(viewModel: vm)));
    await tester.pump();
    await tester.pump();

    expect(find.text(UserStorage.l10n.memoryLoadFailed), findsOneWidget);
    expect(find.textContaining('RAW_MEMORY_EXCEPTION'), findsNothing);

    final retryButton = find.widgetWithText(TextButton, UserStorage.l10n.retry);
    expect(retryButton, findsOneWidget);
    expect(tester.getSize(retryButton).height, greaterThanOrEqualTo(48));
    expect(
      tester.widget<Text>(find.text(UserStorage.l10n.retry)).style?.color,
      AppColors.primary,
    );

    await tester.tap(retryButton);
    await tester.pumpAndSettle();

    expect(router.calls, 2);
    expect(find.textContaining('Recovered profile.'), findsOneWidget);
  });

  testWidgets('MemoryScreen recovers on pull-to-refresh after transient error',
      (tester) async {
    final router = _FakeMemoryRouter([
      Error(Exception('RAW_MEMORY_PULL_ERROR')),
      const Ok({
        'archived_memory': '# Profile\n\nPulled memory.',
        'recent_buffer': <Map<String, dynamic>>[],
      }),
    ]);
    final vm = MemoryViewModel(router: router);

    await tester.pumpWidget(MaterialApp(home: MemoryScreen(viewModel: vm)));
    await tester.pump();
    await tester.pump();

    expect(find.text(UserStorage.l10n.memoryLoadFailed), findsOneWidget);
    await tester.fling(
      find.text(UserStorage.l10n.memoryLoadFailed),
      const Offset(0, 300),
      1000,
    );
    await tester.pumpAndSettle();

    expect(router.calls, 2);
    expect(find.textContaining('Pulled memory.'), findsOneWidget);
  });

  group('changing what is remembered', () {
    late _MemoryRouter router;
    setUp(() {
      router = _MemoryRouter({
        'archived_memory': '## Food\n- Likes tea',
        'recent_buffer': [
          {
            'memory_id': 'mem_101',
            'content': 'Runs at night',
            'source_agent': 'memory_agent',
            'source_fact_id': '2026/01/20.md#ts_5',
            'created_at': '2026-01-20T12:00:00',
          },
          {
            'memory_id': 'mem_102',
            'content': 'Has a cat',
            'source_agent': 'memex_agent',
            'created_at': '2026-01-21T12:00:00',
          },
        ],
      });
    });

    Future<void> pump(WidgetTester tester) async {
      final vm = MemoryViewModel(router: router);
      addTearDown(vm.dispose);
      await tester.pumpWidget(MaterialApp(home: MemoryScreen(viewModel: vm)));
      await tester.pumpAndSettle();
    }

    testWidgets('each memory says where it came from, and only what is known',
        (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      expect(
        find.text(l10n.memoryOriginRecord('20/01/2026')),
        findsOneWidget,
      );
      expect(
        find.text(l10n.memoryOriginConversation('21/01/2026')),
        findsOneWidget,
      );
      expect(find.text(l10n.memoryOriginProfile), findsOneWidget);
    });

    testWidgets('tapping opens the actions; the source only when it is kept',
        (tester) async {
      final handle = tester.ensureSemantics();
      await pump(tester);
      final l10n = UserStorage.l10n;
      expect(find.text(l10n.memoryForget), findsNothing);

      await tester.tap(find.text('Runs at night'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.memorySeeSource), findsOneWidget);
      expect(find.text(l10n.memoryCorrect), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      await tester.tap(find.text('Likes tea'));
      await tester.pumpAndSettle();
      expect(find.text(l10n.memorySeeSource), findsNothing);
      expect(find.text(l10n.memoryForget), findsOneWidget);
      handle.dispose();
    });

    testWidgets('corrects with the text of the person', (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      await tester.tap(find.text('Has a cat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.memoryCorrect));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Has two cats');
      await tester.tap(find.text(l10n.save));
      await tester.pumpAndSettle();
      expect(router.corrected, [('mem_102', 'Has two cats')]);
    });

    testWidgets('forgets and undoes', (tester) async {
      await pump(tester);
      final l10n = UserStorage.l10n;
      await tester.tap(find.text('Has a cat'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.memoryForget));
      await tester.pumpAndSettle();
      expect(find.text('Has a cat'), findsNothing);

      await tester.tap(find.text(l10n.undoAction));
      await tester.pumpAndSettle();
      expect(find.text('Has a cat'), findsOneWidget);
    });

    testWidgets('a rewritten profile shows before, now and why, and waits',
        (tester) async {
      router.data['profile_review'] = {
        'at': '2026-01-22T12:00:00',
        'previous_profile': '## Food\n- Likes coffee',
        'because': [
          {'content': 'Changed to tea'},
        ],
      };
      await pump(tester);
      final l10n = UserStorage.l10n;
      expect(find.text(l10n.memoryUpdateSummary(1)), findsOneWidget);
      await tester.tap(find.text(l10n.memoryUpdateTitle));
      await tester.pumpAndSettle();
      expect(find.text('Likes coffee'), findsOneWidget);
      expect(find.text('Changed to tea'), findsOneWidget);
      expect(router.kept, isNull);

      await tester.tap(find.text(l10n.memoryUpdateKeepOld));
      await tester.pumpAndSettle();
      expect(router.kept, isFalse);
      expect(find.text(l10n.memoryUpdateTitle), findsNothing);
    });
  });
}

class _MemoryRouter extends _FakeMemoryRouter {
  _MemoryRouter(this.data) : super(const []);

  final Map<String, dynamic> data;
  final corrected = <(String?, String)>[];
  bool? kept;
  Object? _removed;

  List<Object?> get _recent => data['recent_buffer'] as List<Object?>;

  @override
  Future<Result<Map<String, dynamic>>> getMemory() async => Ok(data);

  @override
  Future<Result<void>> correctMemory(UserMemoryEntry entry, String text) async {
    corrected.add((entry.memoryId, text));
    return const Ok.v();
  }

  @override
  Future<Result<ForgottenMemory>> forgetMemory(UserMemoryEntry entry) async {
    _removed = _recent.removeLast();
    return Ok(_Forgotten());
  }

  @override
  Future<Result<void>> restoreMemory(ForgottenMemory forgotten) async {
    _recent.add(_removed);
    return const Ok.v();
  }

  @override
  Future<Result<void>> resolveMemoryUpdate({required bool keepNew}) async {
    kept = keepNew;
    data.remove('profile_review');
    return const Ok.v();
  }
}

class _Forgotten extends Fake implements ForgottenMemory {}
