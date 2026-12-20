import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:memex/data/repositories/memex_router.dart';
import 'package:memex/domain/models/todo_item.dart';
import 'package:memex/domain/models/todo_shortcut_settings.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/todo/view_models/todo_viewmodel.dart';
import 'package:memex/ui/todo/widgets/todo_editor_page.dart';
import 'package:memex/utils/result.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PhotoStubRouter implements MemexRouter {
  _PhotoStubRouter({
    this.storePhotosHandler,
  });

  Future<Result<List<String>>> Function(List<String> sourcePaths)?
      storePhotosHandler;

  @override
  Future<Result<List<String>>> storeTodoPhotos(
    List<String> sourcePaths,
  ) async {
    if (storePhotosHandler != null) {
      return storePhotosHandler!(sourcePaths);
    }
    return Ok([
      for (var i = 0; i < sourcePaths.length; i++) 'fs://todo_photo_$i.jpg',
    ]);
  }

  @override
  Future<Result<String?>> todoAttachmentPath(String reference) async =>
      const Ok(null);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
  });

  Future<({Future<TodoDraft?> Function() result})> openEditor(
    WidgetTester tester, {
    TodoItem? item,
    TodoDraft? initialDraft,
    TodoViewModel? photos,
  }) async {
    Future<TodoDraft?>? dialogFuture;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                key: const ValueKey('open_editor'),
                onPressed: () {
                  dialogFuture = showTodoEditorDialog(
                    context: context,
                    settings: TodoShortcutSettings.defaults,
                    item: item,
                    initialDraft: initialDraft,
                    photos: photos,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open_editor')));
    await tester.pumpAndSettle();
    return (result: () => dialogFuture!);
  }

  Future<void> triggerSystemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  group('clean editor dismissal', () {
    testWidgets('Cancel pops immediately without confirmation dialog',
        (tester) async {
      final handle = await openEditor(tester);

      await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('todo_text')), findsNothing);
      expect(await handle.result(), isNull);
    });

    testWidgets('system back pops immediately without confirmation dialog',
        (tester) async {
      final handle = await openEditor(tester);

      await triggerSystemBack(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('todo_text')), findsNothing);
      expect(await handle.result(), isNull);
    });
  });

  group('dirty editor discard guard', () {
    testWidgets(
        'modified title shows confirmation on Cancel; keeping preserves edits, confirming pops null',
        (tester) async {
      final handle = await openEditor(tester);

      await tester.enterText(
        find.byKey(const ValueKey('todo_text')),
        'Unsaved task title',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(UserStorage.l10n.discardChangesTitle), findsOneWidget);

      // Keep editing
      await tester.tap(find.byKey(const ValueKey('todo_discard_keep')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('todo_text')))
            .controller!
            .text,
        'Unsaved task title',
      );

      // Cancel again and confirm discard
      await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('todo_text')), findsNothing);
      expect(await handle.result(), isNull);
    });

    testWidgets(
        'modified title shows confirmation on system back; keeping preserves edits, confirming pops null',
        (tester) async {
      final handle = await openEditor(tester);

      await tester.enterText(
        find.byKey(const ValueKey('todo_text')),
        'Back gesture draft',
      );
      await tester.pumpAndSettle();

      await triggerSystemBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_keep')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);

      await triggerSystemBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_confirm')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('todo_text')), findsNothing);
      expect(await handle.result(), isNull);
    });

    testWidgets('added subtask marks editor dirty on Cancel and back',
        (tester) async {
      final handle = await openEditor(tester);

      await tester.ensureVisible(
        find.byKey(const ValueKey('todo_advanced_toggle')),
      );
      await tester.tap(find.byKey(const ValueKey('todo_advanced_toggle')));
      await tester.pumpAndSettle();

      await tester
          .ensureVisible(find.byKey(const ValueKey('todo_subtask_new')));
      await tester.enterText(
        find.byKey(const ValueKey('todo_subtask_new')),
        'First step',
      );
      await tester.tap(find.byKey(const ValueKey('todo_subtask_add')));
      await tester.pumpAndSettle();

      await triggerSystemBack(tester);
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_keep')));
      await tester.pumpAndSettle();
      expect(find.text('First step'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_dialog_cancel')));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_confirm')));
      await tester.pumpAndSettle();
      expect(await handle.result(), isNull);
    });

    testWidgets('picked photo marks editor dirty on Cancel and back',
        (tester) async {
      final router = _PhotoStubRouter();
      final vm = TodoViewModel(
        router: router,
        autoSyncOnLoad: false,
        pickPhoto: (_) async => '/tmp/synthetic_photo.jpg',
      );
      addTearDown(vm.dispose);

      final handle = await openEditor(tester, photos: vm);

      await tester.tap(find.byKey(const ValueKey('todo_photo_gallery')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('todo_photo_0')), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(AlertDialog), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('todo_discard_confirm')));
      await tester.pumpAndSettle();
      expect(await handle.result(), isNull);
    });
  });

  group('async saving feedback', () {
    testWidgets(
        'while _storedPhotos() is pending, Save shows loading indicator, Save and Cancel are disabled, and back is ignored',
        (tester) async {
      final completer = Completer<Result<List<String>>>();
      final router = _PhotoStubRouter(
        storePhotosHandler: (_) => completer.future,
      );
      final vm = TodoViewModel(
        router: router,
        autoSyncOnLoad: false,
        pickPhoto: (ImageSource _) async => '/tmp/pending_photo.jpg',
      );
      addTearDown(vm.dispose);

      final handle = await openEditor(tester, photos: vm);

      await tester.enterText(
        find.byKey(const ValueKey('todo_text')),
        'Task with photo',
      );
      await tester.tap(find.byKey(const ValueKey('todo_photo_gallery')));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byKey(const ValueKey('todo_dialog_save')));
      await tester.pump();

      expect(
        find.byKey(const ValueKey('todo_dialog_save_loading')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('todo_dialog_save')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );

      final saveButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('todo_dialog_save')),
      );
      final cancelButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('todo_dialog_cancel')),
      );
      expect(saveButton.onPressed, isNull);
      expect(cancelButton.onPressed, isNull);

      // System back is ignored while saving (no pop, no discard dialog).
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byKey(const ValueKey('todo_text')), findsOneWidget);

      completer.complete(const Ok(['fs://stored_photo_0.jpg']));
      await tester.pumpAndSettle();

      final draft = await handle.result();
      expect(draft, isNotNull);
      expect(draft!.text, 'Task with photo');
      expect(draft.attachments, ['fs://stored_photo_0.jpg']);
    });

    testWidgets(
        'when _storedPhotos() fails, saving state resets and buttons re-enable',
        (tester) async {
      final completer = Completer<Result<List<String>>>();
      final router = _PhotoStubRouter(
        storePhotosHandler: (_) => completer.future,
      );
      final vm = TodoViewModel(
        router: router,
        autoSyncOnLoad: false,
        pickPhoto: (ImageSource _) async => '/tmp/failing_photo.jpg',
      );
      addTearDown(vm.dispose);

      await openEditor(tester, photos: vm);

      await tester.enterText(
        find.byKey(const ValueKey('todo_text')),
        'Task with failing photo',
      );
      await tester.tap(find.byKey(const ValueKey('todo_photo_gallery')));
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byKey(const ValueKey('todo_dialog_save')));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('todo_dialog_save_loading')),
        findsOneWidget,
      );

      completer.complete(Error<List<String>>(StateError('disk full')));
      await tester.pump(const Duration(milliseconds: 400));

      expect(
        find.byKey(const ValueKey('todo_dialog_save_loading')),
        findsNothing,
      );
      final saveButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('todo_dialog_save')),
      );
      final cancelButton = tester.widget<TextButton>(
        find.byKey(const ValueKey('todo_dialog_cancel')),
      );
      expect(saveButton.onPressed, isNotNull);
      expect(cancelButton.onPressed, isNotNull);
    });
  });
}
