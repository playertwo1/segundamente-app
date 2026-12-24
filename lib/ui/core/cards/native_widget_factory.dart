import 'package:memex/ui/core/cards/card_values.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:memex/ui/insight/widgets/insight_cards/map_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/route_map_card.dart';
import 'package:memex/ui/core/widgets/html_webview_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/highlight_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/composition_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/contrast_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/gallery_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/bubble_chart_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/progress_chart_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/radar_chart_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/trend_chart_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/bar_chart_card.dart';
import 'package:memex/ui/insight/widgets/insight_cards/timeline_card.dart';
import 'package:memex/ui/core/widgets/related_facts_list.dart'; // Import RelatedFactsList
import 'package:memex/ui/insight/widgets/insight_cards/summary_card.dart'; // Import SummaryCard
import 'package:memex/utils/user_storage.dart';

typedef NativeWidgetBuilder = Widget? Function(Map<String, dynamic> data);

/// Factory to create native widgets based on template name
class NativeWidgetFactory {
  // Registry of supported native widgets
  static final Map<String, NativeWidgetBuilder> _registry = {
    'map_card_v1': _buildMapCard,
    'route_map_card_v1': _buildRouteMapCard,
    'highlight_card_v1': _buildQuoteCard,
    'composition_card_v1': _buildCompositionCard,
    'contrast_card_v1': _buildReframingCard,
    'gallery_card_v1': _buildChronicleCard,
    'bubble_chart_card_v1': _buildBubbleCard,
    'progress_chart_card_v1': _buildProgressCard,
    'radar_chart_card_v1': _buildRadarCard,
    'trend_chart_card_v1': _buildTrendCard,
    'bar_chart_card_v1': _buildBarCard,
    'timeline_card_v1': _buildTimelineCard,
    'summary_card_v1': _buildSummaryCard,
  };

  static final Map<String, NativeWidgetBuilder> _detailRegistry = {
    'map_card_v1': _buildMapCardDetail,
    'route_map_card_v1': _buildRouteMapCardDetail,
    'highlight_card_v1':
        _buildQuoteCard, // Detail view is same as list view for now
    'composition_card_v1':
        _buildCompositionCard, // Detail view is same as list view
    'contrast_card_v1': _buildReframingCard, // Detail view is same as list view
    'gallery_card_v1': _buildChronicleCard, // Detail view is same as list view
    'bubble_chart_card_v1':
        _buildBubbleCard, // Detail view is same as list view
    'progress_chart_card_v1':
        _buildProgressCard, // Detail view is same as list view
    'radar_chart_card_v1': _buildRadarCard, // Detail view is same as list view
    'trend_chart_card_v1': _buildTrendCard, // Detail view is same as list view
    'bar_chart_card_v1': _buildBarCard, // Detail view is same as list view
    'timeline_card_v1': _buildTimelineCard, // Detail view is same as list view
    'summary_card_v1': _buildSummaryCard, // Detail view is same as list view
  };

  /// Build a native widget by template name
  static Widget? build(String template, Map<String, dynamic> data) {
    final builder = _registry[template];
    if (builder != null) {
      final widget = builder(data);
      if (widget != null) {
        return _wrapWithInjectors(widget, data, isDetail: false);
      }
    }
    return null;
  }

  /// Build a native widget detail view by template name
  static Widget? buildDetail(String template, Map<String, dynamic> data) {
    final builder = _detailRegistry[template];
    if (builder != null) {
      final widget = builder(data);
      if (widget != null) {
        return _wrapWithInjectors(widget, data, isDetail: true);
      }
    }
    return null;
  }

  static Widget _wrapWithInjectors(Widget widget, Map<String, dynamic> data,
      {required bool isDetail}) {
    if (!isDetail) {
      return widget;
    }

    final children = <Widget>[widget];

    // 1. Extension HTML
    // Try snake_case first, then camelCase
    final extHtml = data['ext_html'] ?? data['extHtml'];
    if (extHtml is String && extHtml.isNotEmpty) {
      children.add(_buildSnippet(extHtml));
    }

    // 2. Related Facts — skip in detail mode since InsightDetailPage
    //    already renders related_cards, avoiding duplicate display.
    if (!isDetail) {
      final relatedFacts = data['related_fact_ids'] ?? data['related_facts'];
      if (relatedFacts is List && relatedFacts.isNotEmpty) {
        final factIds = relatedFacts
            .map((e) => e is Map ? e['id'] as String? : e.toString())
            .where((e) => e != null && e.isNotEmpty)
            .cast<String>()
            .toList();

        if (factIds.isNotEmpty) {
          children.add(RelatedFactsList(factIds: factIds));
        }
      }
    }

    if (children.length == 1) {
      return widget;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  static Widget _buildSnippet(String html) {
    return HtmlWebViewCard(
      html: html,
      config: const HtmlWebViewConfig.snippet(),
    );
  }

  /// SummaryCard builder
  static Widget? _buildSummaryCard(Map<String, dynamic> data) {
    final metrics =
        cardMaps(data['metrics']).map(SummaryMetric.fromJson).toList();

    final highlights =
        cardMaps(data['highlights']).map(SummaryHighlight.fromJson).toList();

    final badge = cardMap(data['badge']);

    // Use generic insight key or fallback
    final insightContent = cardText(data['insight']) ?? '';
    final insightTitle = cardText(data['insight_title']) ?? 'Agent Insight';

    return SummaryCard(
      tag: cardText(data['tag']) ?? 'REVIEW',
      title: cardText(data['title']) ?? 'Summary',
      date: cardText(data['date']) ?? '',
      badge: badge,
      insightTitle: insightTitle,
      insightContent: insightContent,
      metrics: metrics,
      highlightsTitle: cardText(data['highlights_title']) ?? 'Highlights',
      highlights: highlights,
    );
  }

  /// MapCard builder
  static Widget? _buildMapCard(Map<String, dynamic> data,
      {bool isDetail = false}) {
    // Validate locations
    final locationsList = data['locations'];
    if (locationsList is! List || locationsList.isEmpty) {
      return null;
    }

    final locations = locationsList
        .map((l) {
          if (l is Map && l.containsKey('lat') && l.containsKey('lng')) {
            try {
              final lat = (l['lat'] as num).toDouble();
              final lng = (l['lng'] as num).toDouble();
              final name = cardText(l['name']);
              return MapLocation(point: LatLng(lat, lng), name: name);
            } catch (e) {
              return null;
            }
          }
          return null;
        })
        .whereType<MapLocation>()
        .toList();

    // If no valid locations found after parsing, return null
    if (locations.isEmpty) {
      return null;
    }

    return MapCard(
      title: cardText(data['title']) ?? UserStorage.l10n.footprintMap,
      // Support both snake_case (legacy/internal) and camelCase (server) keys
      infoTitle: cardText(data['infoTitle'] ?? data['info_title']),
      infoDetail: cardText(data['infoDetail'] ?? data['info_detail']),
      insight: cardText(data['insight']),
      locations: locations,
      isDetail: isDetail,
    );
  }

  /// MapCard Detail builder
  static Widget? _buildMapCardDetail(Map<String, dynamic> data) {
    return _buildMapCard(data, isDetail: true);
  }

  /// RouteMapCard Detail builder
  static Widget? _buildRouteMapCardDetail(Map<String, dynamic> data) {
    return _buildRouteMapCard(data, isDetail: true);
  }

  /// RouteMapCard builder
  static Widget? _buildRouteMapCard(Map<String, dynamic> data,
      {bool isDetail = false}) {
    // Validate locations
    final locationsList = data['locations'];
    if (locationsList is! List || locationsList.isEmpty) {
      return null;
    }

    final locations = locationsList
        .map((l) {
          if (l is Map && l.containsKey('lat') && l.containsKey('lng')) {
            try {
              final lat = (l['lat'] as num).toDouble();
              final lng = (l['lng'] as num).toDouble();
              final name = cardText(l['name']);
              return MapLocation(point: LatLng(lat, lng), name: name);
            } catch (e) {
              return null;
            }
          }
          return null;
        })
        .whereType<MapLocation>()
        .toList();

    // If no valid locations found after parsing, return null
    if (locations.isEmpty) {
      return null;
    }

    return RouteMapCard(
      title: cardText(data['title']) ?? UserStorage.l10n.footprintPath,
      locations: locations,
      insight: cardText(data['insight']),
      isDetail: isDetail,
    );
  }

  /// QuoteCard builder
  static Widget? _buildQuoteCard(Map<String, dynamic> data) {
    return HighlightCard(
      title: cardText(data['title']) ?? 'INSIGHT',
      quoteContent: cardText(data['quote_content']) ?? '',
      quoteHighlight: cardText(data['quote_highlight']),
      footer: cardText(data['footer']),
      theme: cardText(data['theme']),
      date: cardText(data['date']),
      insight: cardText(data['insight']),
    );
  }

  /// CompositionCard builder
  static Widget? _buildCompositionCard(Map<String, dynamic> data) {
    final headlineItems =
        cardMaps(data['headline_items']).map(HeadlineItem.fromJson).toList();
    final items =
        cardMaps(data['items']).map(CompositionItem.fromJson).toList();

    return CompositionCard(
      title: cardText(data['title']) ?? UserStorage.l10n.lifeCompositionTable,
      badge: cardText(data['badge']),
      headlineItems: headlineItems,
      items: items,
      footer: cardText(data['footer']),
      insight: cardText(data['insight']),
    );
  }

  /// ReframingCard builder
  static Widget? _buildReframingCard(Map<String, dynamic> data) {
    return ContrastCard(
      title: cardText(data['title']) ?? UserStorage.l10n.emotionReframe,
      emotion: cardText(data['emotion']) ?? 'negative',
      // Support new generic keys (context_section/highlight_section) and legacy specific keys
      oldPerspective: cardMap(data['context_section']) ??
          cardMap(data['old_perspective']) ??
          <String, dynamic>{},
      newPerspective: cardMap(data['highlight_section']) ??
          cardMap(data['new_perspective']) ??
          <String, dynamic>{},
      insight: cardText(data['insight']),
    );
  }

  /// ChronicleCard builder
  static Widget? _buildChronicleCard(Map<String, dynamic> data) {
    final images =
        cardMaps(data['images']).map(ChronicleImage.fromJson).toList();

    return GalleryCard(
      title: cardText(data['title']) ?? UserStorage.l10n.chronicleOfThings,
      headline: cardText(data['headline']) ?? '',
      images: images,
      content: cardText(data['content']),
      insight: cardText(data['insight']),
    );
  }

  /// BubbleCard builder
  static Widget? _buildBubbleCard(Map<String, dynamic> data) {
    final bubbles =
        cardMaps(data['bubbles']).map(InsightBubble.fromJson).toList();

    return BubbleChartCard(
      title: cardText(data['title']) ?? 'KEYWORDS',
      bubbles: bubbles,
      footer: cardText(data['footer']),
      insight: cardText(data['insight']),
    );
  }

  /// ProgressCard builder
  static Widget? _buildProgressCard(Map<String, dynamic> data) {
    final items = cardMaps(data['items']).map(ProgressItem.fromJson).toList();

    return ProgressChartCard(
      title: cardText(data['title']) ?? UserStorage.l10n.goalProgress,
      subtitle: cardText(data['subtitle']),
      current: (cardNumber(data['current']) ?? 0).toDouble(),
      target: (cardNumber(data['target']) ?? 100).toDouble(),
      centerText: cardText(data['center_text']),
      items: items,
      insight: cardText(data['insight']),
    );
  }

  /// RadarCard builder
  static Widget? _buildRadarCard(Map<String, dynamic> data) {
    final dimensions =
        cardMaps(data['dimensions']).map(RadarDimension.fromJson).toList();

    return RadarChartCard(
      title: cardText(data['title']) ?? 'BALANCE',
      badge: cardText(data['badge']),
      centerValue: cardText(data['center_value'] ?? data['centerValue']) ?? '0',
      centerLabel: cardText(data['center_label'] ?? data['centerLabel']) ?? '',
      color: cardText(data['color']) ?? '#8B5CF6',
      dimensions: dimensions,
      insight: cardText(data['insight']),
    );
  }

  /// TrendCard builder
  static Widget? _buildTrendCard(Map<String, dynamic> data) {
    final points = cardMaps(data['points']).map(TrendPoint.fromJson).toList();

    return TrendChartCard(
      title: cardText(data['title']) ?? UserStorage.l10n.trendChart,
      topRightText: cardText(data['top_right_text'] ?? data['topRightText']),
      points: points,
      highlightInfo: cardMap(data['highlight_info']),
      color: cardText(data['color']) ?? '#6366F1',
      insight: cardText(data['insight']),
    );
  }

  /// BarCard builder
  static Widget? _buildBarCard(Map<String, dynamic> data) {
    final items = cardMaps(data['items']).map(BarItem.fromJson).toList();

    return BarChartCard(
      title: cardText(data['title']) ?? UserStorage.l10n.comparisonChart,
      subtitle: cardText(data['subtitle']),
      unit: cardText(data['unit']) ?? '',
      items: items,
      insight: cardText(data['insight']),
    );
  }

  /// TimelineCard builder
  static Widget? _buildTimelineCard(Map<String, dynamic> data) {
    final items = cardMaps(data['items']).map(TimelineItem.fromJson).toList();

    return TimelineCard(
      title: cardText(data['title']) ?? UserStorage.l10n.todayTimeFlow,
      items: items,
      insight: cardText(data['insight']),
    );
  }
}
