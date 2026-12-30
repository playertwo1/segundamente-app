import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:memex/data/services/event_bus_service.dart';
import 'package:memex/db/app_database.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/card_attachments/card_attachment_data.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/core/themes/app_theme.dart';
import 'package:memex/ui/core/themes/bundled_google_fonts.dart';
import 'package:memex/ui/core/widgets/agent_logo_loading.dart';
import 'package:memex/ui/main_screen/widgets/action_center_sheet.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _buildSheetHost(Widget child) {
  return MaterialApp(
    theme: AppTheme.amoledTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    configureBundledGoogleFonts();
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    await EventBusService.instance.connect();
  });

  tearDownAll(() async {
    EventBusService.instance.clearHandlers();
    await EventBusService.instance.disconnect();
  });

  testWidgets('ActionCenterSheet fills the screen with the AMOLED surface', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    AppDatabase.setTestInstance(database);
    addTearDown(database.close);

    await tester.pumpWidget(
      _buildSheetHost(
        ActionCenterSheet(loadPendingAttachments: () async => []),
      ),
    );
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pumpAndSettle();

    expect(find.text(UserStorage.l10n.actionCenterTitle), findsOneWidget);
    expect(find.text(UserStorage.l10n.noPendingActions), findsOneWidget);

    final fadeTransition = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(ActionCenterSheet),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fadeTransition.opacity.value, 1.0);

    final sheet = tester.widget<Container>(
      find
          .descendant(
            of: find.byType(ActionCenterSheet),
            matching: find.byType(Container),
          )
          .first,
    );
    final decoration = sheet.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.background);
    expect(decoration.borderRadius, isNull);
    expect(decoration.boxShadow, isNull);
  });

  testWidgets(
    'ActionCenterSheet fades in empty state after transitioning from non-empty',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(database);
      addTearDown(database.close);

      var pendingItems = <CardAttachmentData>[
        const CardAttachmentData(id: 'item-1', type: 'type_a', data: {}),
      ];

      await tester.pumpWidget(
        _buildSheetHost(
          ActionCenterSheet(
            loadPendingAttachments: () async => pendingItems,
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();

      expect(find.text(UserStorage.l10n.noPendingActions), findsNothing);

      pendingItems = const [];
      await tester.runAsync(() async {
        EventBusService.instance.emitEvent(AttachmentsChangedMessage());
        await Future<void>.delayed(Duration.zero);
      });
      await tester.pumpAndSettle();

      expect(find.text(UserStorage.l10n.noPendingActions), findsOneWidget);
      final fadeTransition = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(ActionCenterSheet),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fadeTransition.opacity.value, 1.0);
    },
  );

  testWidgets(
    'ActionCenterSheet shows localized error state and recovers on Retry',
    (tester) async {
      final handle = tester.ensureSemantics();
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(database);
      addTearDown(database.close);

      var attempts = 0;

      await tester.pumpWidget(
        _buildSheetHost(
          ActionCenterSheet(
            loadPendingAttachments: () async {
              attempts += 1;
              if (attempts == 1) {
                throw StateError('database read failed');
              }
              return const [];
            },
          ),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();

      expect(find.byType(AgentLogoLoading), findsNothing);
      expect(find.text(UserStorage.l10n.dataLoadFailedRetry), findsOneWidget);
      expect(find.text(UserStorage.l10n.retry), findsOneWidget);

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.tap(find.text(UserStorage.l10n.retry));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(find.text(UserStorage.l10n.dataLoadFailedRetry), findsNothing);
      expect(find.text(UserStorage.l10n.noPendingActions), findsOneWidget);

      final fadeTransition = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(ActionCenterSheet),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fadeTransition.opacity.value, 1.0);
      handle.dispose();
    },
  );

  testWidgets(
    'ActionCenterSheet close control and title meet accessibility guidelines',
    (tester) async {
      final handle = tester.ensureSemantics();
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(database);
      addTearDown(database.close);

      await tester.pumpWidget(
        _buildSheetHost(
          ActionCenterSheet(loadPendingAttachments: () async => []),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();

      final titleSemantics = tester.getSemantics(
        find.text(UserStorage.l10n.actionCenterTitle),
      );
      expect(
        titleSemantics,
        matchesSemantics(
          label: UserStorage.l10n.actionCenterTitle,
          isHeader: true,
        ),
      );

      expect(
        find.descendant(
          of: find.byType(ActionCenterSheet),
          matching: find.byType(ExcludeSemantics),
        ),
        findsAtLeastNWidgets(1),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    },
  );

  testWidgets(
    'ActionCenterSheet clear controls expose button semantics, >=48dp targets, and flat AMOLED type menu',
    (tester) async {
      final handle = tester.ensureSemantics();
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(database);
      addTearDown(database.close);

      const items = [
        CardAttachmentData(id: 'item-1', type: 'type_a', data: {}),
        CardAttachmentData(id: 'item-2', type: 'type_b', data: {}),
      ];

      await tester.pumpWidget(
        _buildSheetHost(
          ActionCenterSheet(loadPendingAttachments: () async => items),
        ),
      );
      await tester.runAsync(() => GoogleFonts.pendingFonts());
      await tester.pumpAndSettle();

      final clearAllFinder = find.bySemanticsLabel(
        UserStorage.l10n.dismissAllNotifications,
      );
      final typeMenuFinder = find.bySemanticsLabel(
        UserStorage.l10n.dismissByType,
      );

      expect(clearAllFinder, findsOneWidget);
      expect(typeMenuFinder, findsOneWidget);

      expect(
        tester.getSemantics(clearAllFinder),
        matchesSemantics(
          label: UserStorage.l10n.dismissAllNotifications,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );
      expect(
        tester.getSemantics(typeMenuFinder),
        matchesSemantics(
          label: UserStorage.l10n.dismissByType,
          isButton: true,
          isEnabled: true,
          hasEnabledState: true,
          hasTapAction: true,
        ),
      );

      final clearAllSize = tester.getSize(clearAllFinder);
      expect(
          clearAllSize.width, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(
        clearAllSize.height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );

      final typeMenuSize = tester.getSize(typeMenuFinder);
      expect(
          typeMenuSize.width, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(
        typeMenuSize.height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.tap(typeMenuFinder);
      await tester.pumpAndSettle();

      expect(find.text(UserStorage.l10n.dismissByType), findsOneWidget);
      final optionsContainer = tester.widget<Container>(
        find
            .ancestor(
              of: find.text(UserStorage.l10n.dismissByType),
              matching: find.byType(Container),
            )
            .first,
      );
      final optionsDecoration = optionsContainer.decoration! as BoxDecoration;
      expect(optionsDecoration.boxShadow, isNull);
      expect(optionsDecoration.border, Border.all(color: AppColors.divider));

      handle.dispose();
    },
  );

  testWidgets(
    'ActionCenterSheet empty state fades in to full opacity and respects disableAnimations',
    (tester) async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      AppDatabase.setTestInstance(database);
      addTearDown(database.close);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            theme: AppTheme.amoledTheme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ActionCenterSheet(loadPendingAttachments: () async => []),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      final fade = tester.widget<FadeTransition>(
        find.descendant(
          of: find.byType(ActionCenterSheet),
          matching: find.byType(FadeTransition),
        ),
      );
      expect(fade.opacity.value, 1.0);
    },
  );
}
