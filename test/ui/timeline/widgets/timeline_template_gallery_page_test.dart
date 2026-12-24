// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/l10n/app_localizations.dart';
import 'package:memex/ui/timeline/widgets/timeline_template_gallery_page.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioGlobalChannel = MethodChannel('xyz.luan/audioplayers.global');
  const audioGlobalEventsChannel =
      MethodChannel('xyz.luan/audioplayers.global/events');
  const audioChannel = MethodChannel('xyz.luan/audioplayers');

  final registeredChannels = <MethodChannel>[];

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in [
      audioGlobalChannel,
      audioGlobalEventsChannel,
    ]) {
      messenger.setMockMethodCallHandler(channel, (_) async => null);
      registeredChannels.add(channel);
    }
    messenger.setMockMethodCallHandler(audioChannel, (call) async {
      final args = call.arguments;
      if (args is Map && args['playerId'] is String) {
        final playerChannel = MethodChannel(
          'xyz.luan/audioplayers/events/${args['playerId']}',
        );
        messenger.setMockMethodCallHandler(playerChannel, (_) async => null);
        registeredChannels.add(playerChannel);
      }
      return null;
    });
    registeredChannels.add(audioChannel);
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final channel in registeredChannels) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    registeredChannels.clear();
  });

  testWidgets(
    'renders gallery sections, exposes button semantics on wrapped cards, and opens preview on tap',
    (tester) async {
      final semanticsHandle = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TimelineTemplateGalleryPage(),
          ),
        );
        await tester.pump(const Duration(milliseconds: 300));

        expect(
          find.text(UserStorage.l10n.timelineTemplateGalleryTitle),
          findsOneWidget,
        );

        final sections = UserStorage.l10n.timelineTemplateGallerySections;
        expect(sections, isNotEmpty);
        expect(find.text(sections.first.title), findsOneWidget);

        // Find the first wrapped template item to verify InkWell + button Semantics + tap navigation.
        final wrappedItem = sections
            .expand((section) => section.items)
            .firstWhere((item) => item.wrapped);

        final listView = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text(wrappedItem.label),
          300,
          scrollable: listView,
        );
        await tester.pump(const Duration(milliseconds: 200));

        final semanticsFinder = find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.button == true &&
              widget.properties.label == wrappedItem.label,
        );
        expect(semanticsFinder, findsOneWidget);

        final semanticsNode = tester.getSemantics(semanticsFinder);
        expect(
          semanticsNode.flagsCollection.isButton,
          isTrue,
        );

        // Wrapped card uses InkWell inside Material instead of bare GestureDetector.
        final inkWells = find.descendant(
          of: semanticsFinder,
          matching: find.byType(InkWell),
        );
        expect(inkWells, findsAtLeastNWidgets(1));

        await tester.tap(inkWells.first);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));

        // Preview page should now be pushed on top of the gallery.
        expect(find.text(wrappedItem.title), findsWidgets);
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
      } finally {
        semanticsHandle.dispose();
      }
    },
  );
}
