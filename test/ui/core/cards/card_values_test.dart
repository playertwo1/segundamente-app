import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:memex/ui/core/cards/card_values.dart';
import 'package:memex/ui/core/cards/native_card_factory.dart';
import 'package:memex/ui/core/cards/native_widget_factory.dart';
import 'package:memex/ui/insight/widgets/insight_cards/route_map_card.dart';
import 'package:memex/utils/user_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await UserStorage.initL10n();
  });

  test('readers accept what the model tends to send', () {
    expect(cardText(12), '12');
    expect(cardText({'a': 1}), isNull);
    expect(cardNumber('3,5'), 3.5);
    expect(cardNumber(double.nan), isNull);
    expect(cardDouble(-23), -23.0);
    expect(
        cardMaps([
          null,
          'x',
          {'a': 1}
        ]),
        [
          {'a': 1},
        ]);
    expect(cardTexts(['a', null, 2]), ['a', '2']);
  });

  Future<void> show(WidgetTester tester, Widget card) => tester.pumpWidget(
        MaterialApp(home: Scaffold(body: SingleChildScrollView(child: card))),
      );

  for (final (template, data) in <(String, Map<String, dynamic>)>[
    (
      'metric',
      {
        'items': [
          null,
          {'title': 7, 'value': '12', 'unit': 3}
        ]
      }
    ),
    ('place', {'name': 99, 'address': 5}),
    ('rating', {'subject': 1, 'score': '4', 'comment': 2}),
    ('mood', {'mood_name': 'calm', 'intensity': '7', 'trigger': 3}),
    (
      'procedure',
      {
        'steps': [1, null, 'two']
      }
    ),
    (
      'snippet',
      {
        'text': 42,
        'tags': [1, 'a']
      }
    ),
    ('spec_sheet', {'specs': 'none'}),
    (
      'transaction',
      {
        'amount': 10,
        'items': [null, 'x']
      }
    ),
  ]) {
    testWidgets('$template survives unexpected types', (tester) async {
      await show(
        tester,
        NativeCardFactory.build(
          templateId: template,
          data: data,
          title: 'Sample',
          status: 'completed',
          overrideTitle: false,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }

  const oddInsights = <String, Map<String, dynamic>>{
    'bar_chart_card_v1': {
      'items': [
        {'label': 'a', 'value': -3, 'is_highlight': 'true'},
      ],
    },
    'trend_chart_card_v1': {
      'points': [
        {'label': 'a', 'value': -30, 'is_highlight': 1},
        {'label': 'b', 'value': 4},
      ],
    },
    'progress_chart_card_v1': {'current': 0, 'target': 0},
    'radar_chart_card_v1': {
      'dimensions': [
        {'label': 'a', 'value': 500, 'max': 100},
        {'label': 'b', 'value': -5},
        {'label': 'c', 'value': 50},
      ],
    },
    'timeline_card_v1': {
      'items': [
        {'time': 9, 'is_filled_dot': 'yes'},
      ],
    },
    'contrast_card_v1': {
      'context_section': {'content': 1},
      'highlight_section': {'title': 2, 'content': 3},
    },
    'summary_card_v1': {
      'badge': {'text': 7},
    },
  };
  for (final MapEntry(key: template, value: data) in oddInsights.entries) {
    testWidgets('insight $template survives odd values', (tester) async {
      final card = NativeWidgetFactory.build(template, data);
      expect(card, isNotNull);
      await show(tester, card!);
      expect(tester.takeException(), isNull);
    });
  }

  test('map places accept text coordinates and drop impossible ones', () {
    final card = NativeWidgetFactory.build('route_map_card_v1', {
      'locations': [
        {'lat': '-23,5', 'lng': '-46.6', 'name': 'Praça'},
        {'lat': 200, 'lng': 0},
        {'lat': null, 'lng': 1},
      ],
    });
    expect((card! as RouteMapCard).locations.single.name, 'Praça');
  });

  testWidgets('insight cards skip broken items', (tester) async {
    final card = NativeWidgetFactory.build('bar_chart_card_v1', {
      'title': 5,
      'items': [
        null,
        {'label': 1, 'value': '3'}
      ],
    });
    expect(card, isNotNull);
    await show(tester, card!);
    expect(tester.takeException(), isNull);
  });
}
