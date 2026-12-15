import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/repositories/memex_router.dart';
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
    memoryData = data;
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

  testWidgets('MemoryScreen shows localized title and empty states', (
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
    expect(find.text(UserStorage.l10n.longTermProfile), findsOneWidget);
    expect(find.text(UserStorage.l10n.recentBuffer), findsOneWidget);
    expect(find.text(UserStorage.l10n.memoryNoLongTermYet), findsOneWidget);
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
    await tester.tap(find.text(UserStorage.l10n.recentBuffer));
    await tester.pumpAndSettle();

    expect(find.text('Project'), findsOneWidget);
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

    final retryButton =
        find.widgetWithText(TextButton, UserStorage.l10n.retry);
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
}
