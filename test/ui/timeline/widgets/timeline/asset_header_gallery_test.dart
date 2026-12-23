import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/domain/models/card_detail_model.dart';
import 'package:memex/ui/core/themes/app_colors.dart';
import 'package:memex/ui/timeline/widgets/timeline/asset_header_gallery.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const audioplayersGlobalChannel =
      MethodChannel('xyz.luan/audioplayers.global');
  const audioplayersChannel = MethodChannel('xyz.luan/audioplayers');

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await UserStorage.initL10n();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioplayersGlobalChannel, (_) async => null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioplayersChannel, (call) async {
      final args = call.arguments;
      if (call.method == 'setSourceUrl' && args is Map) {
        final playerId = args['playerId']?.toString();
        if (playerId != null && playerId.isNotEmpty) {
          final eventChannel = 'xyz.luan/audioplayers/events/$playerId';
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(MethodChannel(eventChannel),
                  (eventCall) async {
            if (eventCall.method == 'listen') {
              await TestDefaultBinaryMessengerBinding
                  .instance.defaultBinaryMessenger
                  .handlePlatformMessage(
                eventChannel,
                const StandardMethodCodec().encodeSuccessEnvelope({
                  'event': 'audio.onPrepared',
                  'value': true,
                }),
                (_) {},
              );
            }
            return null;
          });
          await TestDefaultBinaryMessengerBinding
              .instance.defaultBinaryMessenger
              .handlePlatformMessage(
            eventChannel,
            const StandardMethodCodec().encodeSuccessEnvelope({
              'event': 'audio.onPrepared',
              'value': true,
            }),
            (_) {},
          );
        }
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioplayersGlobalChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(audioplayersChannel, null);
  });

  testWidgets(
      'empty AssetHeaderGallery uses AMOLED surface and background gradient',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 240,
            child: AssetHeaderGallery(assets: []),
          ),
        ),
      ),
    );

    final container = tester.widget<Container>(find.byType(Container).first);
    final decoration = container.decoration as BoxDecoration;
    final gradient = decoration.gradient as LinearGradient;
    expect(gradient.colors, [AppColors.surface, AppColors.background]);
  });

  testWidgets(
      'AudioPlayerWidget inside AssetHeaderGallery uses AMOLED contrast tokens without BoxShadow',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 360,
            child: AssetHeaderGallery(
              assets: [
                AssetData(
                  type: 'audio',
                  url: '/tmp/sample_voice_note.m4a',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Outer audio backdrop uses AppColors.background (not AppColors.textPrimary).
    final audioContainer = tester
        .widgetList<Container>(
          find.ancestor(
            of: find.byType(AudioPlayerWidget),
            matching: find.byType(Container),
          ),
        )
        .first;
    expect(audioContainer.color, AppColors.background);

    // AudioPlayerWidget card uses AppColors.surface, AppColors.divider border, and no BoxShadow.
    final playerCard = tester.widget<Container>(
      find.descendant(
        of: find.byType(AudioPlayerWidget),
        matching: find.byType(Container),
      ),
    );
    final cardDecoration = playerCard.decoration as BoxDecoration;
    expect(cardDecoration.color, AppColors.surface);
    expect(cardDecoration.boxShadow, isNull);
    expect(
      (cardDecoration.border as Border).top.color,
      AppColors.divider,
    );

    // Music note and play icons use AppColors.textPrimary.
    final musicIcon =
        tester.widget<Icon>(find.byIcon(Icons.music_note_rounded));
    expect(musicIcon.color, AppColors.textPrimary);

    final playIcon =
        tester.widget<Icon>(find.byIcon(Icons.play_circle_fill_rounded));
    expect(playIcon.color, AppColors.textPrimary);

    // Slider uses AppColors.primary and AppColors.divider.
    final sliderTheme = tester.widget<SliderTheme>(
      find.descendant(
        of: find.byType(AudioPlayerWidget),
        matching: find.byType(SliderTheme),
      ),
    );
    expect(sliderTheme.data.activeTrackColor, AppColors.primary);
    expect(sliderTheme.data.thumbColor, AppColors.primary);
    expect(sliderTheme.data.inactiveTrackColor, AppColors.divider);

    // Timestamps use AppColors.textSecondary.
    final timestampTexts = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(AudioPlayerWidget),
            matching: find.text('00:00'),
          ),
        )
        .toList();
    expect(timestampTexts, hasLength(2));
    for (final text in timestampTexts) {
      expect(text.style?.color, AppColors.textSecondary);
    }
  });
}
