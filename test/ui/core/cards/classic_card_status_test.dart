import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/cards/templates/classic_card.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  testWidgets(
      'failed classic card exposes accessible pill, contrast chevron, and accessible failure sheet',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      const failureReason =
          'Card Agent did not produce a completed persisted card.';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ClassicCard(
              data: {
                'content': 'A card waiting for recovery.',
                'status': 'failed',
                'failure_reason': failureReason,
              },
            ),
          ),
        ),
      );

      expect(find.text(failureReason), findsNothing);

      final pillInkWell = find
          .ancestor(
            of: find.text(UserStorage.l10n.failedStatus),
            matching: find.byType(InkWell),
          )
          .first;
      expect(pillInkWell, findsOneWidget);
      expect(tester.getSize(pillInkWell).height, greaterThanOrEqualTo(48));

      final chevronIcon = tester.widget<Icon>(find.byIcon(Icons.chevron_right));
      expect(chevronIcon.color, AppColors.danger);

      final pillSemantics = tester.getSemantics(pillInkWell);
      expect(
        pillSemantics.label,
        contains(UserStorage.l10n.failedStatus),
      );

      await tester.tap(find.text(UserStorage.l10n.failedStatus));
      await tester.pumpAndSettle();

      expect(find.text(failureReason), findsOneWidget);

      // Drag handle is excluded from semantics.
      expect(find.byType(ExcludeSemantics), findsAtLeastNWidgets(1));

      // Close control is an accessible IconButton >= 48x48dp with localized tooltip.
      final closeButton = find.byTooltip(UserStorage.l10n.close);
      expect(closeButton, findsOneWidget);
      final closeSize = tester.getSize(closeButton);
      expect(closeSize.width, greaterThanOrEqualTo(48));
      expect(closeSize.height, greaterThanOrEqualTo(48));

      await tester.tap(closeButton);
      await tester.pumpAndSettle();
      expect(find.text(failureReason), findsNothing);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('failed classic card without failure_reason shows unknownError',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: {
              'content': 'Card without reason',
              'status': 'failed',
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text(UserStorage.l10n.failedStatus));
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.unknownError), findsOneWidget);
  });

  testWidgets('audio classic card uses AMOLED tokens and button semantics',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ClassicCard(
              data: {
                'content': 'Voice note',
                'audioUrl': 'fs://audio/sample.m4a',
                'status': 'completed',
              },
            ),
          ),
        ),
      );

      final playIconFinder = find.byIcon(Icons.play_arrow_rounded);
      expect(playIconFinder, findsOneWidget);

      final playIcon = tester.widget<Icon>(playIconFinder);
      expect(playIcon.color, AppColors.onPrimary);

      final playMaterial = tester.widget<Material>(
        find
            .ancestor(of: playIconFinder, matching: find.byType(Material))
            .first,
      );
      expect(playMaterial.color, AppColors.primary);

      final playSemantics = tester.getSemantics(
        find.ancestor(of: playIconFinder, matching: find.byType(InkWell)).first,
      );
      expect(playSemantics.label, UserStorage.l10n.playAudioTooltip);

      final customPaint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (widget) =>
              widget is CustomPaint && widget.painter is AudioWaveformPainter,
        ),
      );
      final painter = customPaint.painter! as AudioWaveformPainter;
      expect(painter.color, AppColors.textTertiary);
      expect(painter.activeColor, AppColors.primary);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
      'waiting_for_network classic card shows refresh cue and triggers onRetryTap without triggering card onTap',
      (tester) async {
    var cardTapCount = 0;
    var retryTapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: const {
              'content': 'Offline capture waiting for connection.',
              'status': 'waiting_for_network',
            },
            onTap: () => cardTapCount++,
            onRetryTap: () => retryTapCount++,
          ),
        ),
      ),
    );

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsOneWidget);

    await tester.tap(find.text(UserStorage.l10n.waitingForConnectionStatus));
    await tester.pump();

    expect(retryTapCount, 1);
    expect(cardTapCount, 0);
  });

  testWidgets(
      'waiting_for_network classic card omits refresh icon when onRetryTap is null',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ClassicCard(
            data: {
              'content': 'Static waiting badge.',
              'status': 'waiting_for_network',
            },
          ),
        ),
      ),
    );

    expect(
      find.text(UserStorage.l10n.waitingForConnectionStatus),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.refresh_rounded), findsNothing);
  });
}
