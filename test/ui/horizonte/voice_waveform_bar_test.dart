import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/horizonte/motion/horizonte_motion.dart';
import 'package:memex/ui/horizonte/widgets/voice_waveform_bar.dart';

void main() {
  testWidgets(
      'VoiceWaveformPlaybackBar renders progress, timestamps, and 48dp play button',
      (tester) async {
    var toggled = 0;
    Duration? sought;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: HorizonteTokens.bg,
          body: VoiceWaveformPlaybackBar(
            position: const Duration(seconds: 15),
            duration: const Duration(seconds: 60),
            isPlaying: false,
            playTooltip: 'Play',
            pauseTooltip: 'Pause',
            onTogglePlay: () => toggled++,
            onSeek: (d) => sought = d,
          ),
        ),
      ),
    );

    expect(find.byKey(const ValueKey('voice_waveform_bar')), findsOneWidget);
    expect(find.text('00:15'), findsOneWidget);
    expect(find.text('01:00'), findsOneWidget);

    final playButton = find.byKey(const ValueKey('voice_waveform_play_button'));
    expect(tester.getSize(playButton).width, greaterThanOrEqualTo(48));
    expect(tester.getSize(playButton).height, greaterThanOrEqualTo(48));

    await tester.tap(playButton);
    await tester.pump();
    expect(toggled, 1);

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('voice_waveform_slider')),
    );
    expect(slider.value, 15000);
    expect(slider.max, 60000);
    slider.onChanged!(30000);
    expect(sought, const Duration(seconds: 30));
  });

  testWidgets(
      'VoiceWaveformPlaybackBar handles zero duration and disableAnimations cleanly',
      (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            backgroundColor: HorizonteTokens.bg,
            body: VoiceWaveformPlaybackBar(
              position: Duration.zero,
              duration: Duration.zero,
              isPlaying: true,
              onTogglePlay: _noop,
              onSeek: _noopSeek,
            ),
          ),
        ),
      ),
    );

    expect(find.byType(RepaintBoundary), findsWidgets);
    expect(find.text('00:00'), findsNWidgets(2));
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('voice_waveform_slider')),
    );
    expect(slider.onChanged, isNull);
    expect(slider.max, 1.0);
  });

  testWidgets('tapping the middle of the wave seeks to the middle',
      (tester) async {
    Duration? sought;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VoiceWaveformPlaybackBar(
            position: Duration.zero,
            duration: const Duration(seconds: 60),
            isPlaying: false,
            onTogglePlay: () {},
            onSeek: (d) => sought = d,
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('voice_waveform_bar')));
    await tester.pump();

    expect(sought!.inMilliseconds, closeTo(30000, 500));
  });
}

void _noop() {}

void _noopSeek(Duration _) {}
