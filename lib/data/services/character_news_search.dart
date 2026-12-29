import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:xml/xml.dart';

/// One instance per conversation turn. Never accepts a workspace or transcript.
class CharacterNewsSearch {
  CharacterNewsSearch(
      {this.english = false, this.createClient = http.Client.new});

  final bool english;
  final http.Client Function() createClient;
  int _requests = 0;

  Future<String> search(String query) async {
    final topic = query.trim();
    if (topic.length < 2 ||
        topic.length > 100 ||
        RegExp(r'[@/\\:\r\n]').hasMatch(topic) ||
        RegExp(r'\p{Nd}', unicode: true).allMatches(topic).length >= 7) {
      return 'Use only short public topic keywords without personal details.';
    }
    if (_requests >= 2) {
      return 'Search limit reached. Answer with available evidence.';
    }
    _requests++;
    final uri = Uri.https('news.google.com', '/rss/search', {
      'q': topic,
      'hl': english ? 'en-US' : 'pt-BR',
      'gl': english ? 'US' : 'BR',
      'ceid': english ? 'US:en' : 'BR:pt-419',
    });
    final client = createClient();
    try {
      final data =
          await _fetch(client, uri).timeout(const Duration(seconds: 7));
      final candidates =
          <({DateTime published, Map<String, String> article})>[];
      for (final item in XmlDocument.parse(data).findAllElements('item')) {
        String field(String name) =>
            item.getElement(name)?.innerText.trim() ?? '';
        final title = field('title');
        final publisher = field('source');
        final link = Uri.tryParse(field('link'));
        if (title.isEmpty ||
            title.length > 350 ||
            publisher.isEmpty ||
            publisher.length > 100 ||
            link == null ||
            link.scheme != 'https' ||
            link.host != uri.host ||
            link.userInfo.isNotEmpty ||
            link.toString().length > 1500) {
          continue;
        }
        final DateTime published;
        try {
          published = HttpDate.parse(field('pubDate')).toUtc();
        } on HttpException {
          continue;
        }
        candidates.add((
          published: published,
          article: {
            'headline': title,
            'publisher': publisher,
            'published': published.toIso8601String(),
            'url': link.toString(),
          },
        ));
      }
      candidates.sort((a, b) => b.published.compareTo(a.published));
      final articles = <Map<String, String>>[];
      final seen = <String>{};
      for (final candidate in candidates) {
        if (!seen.add(candidate.article['headline']!.toLowerCase())) continue;
        articles.add(candidate.article);
        if (articles.length == 5) break;
      }
      return jsonEncode({
        'fetched_at': DateTime.now().toUtc().toIso8601String(),
        'headlines': articles,
      });
    } on Exception {
      return 'Search unavailable. Do not claim verification.';
    } finally {
      client.close();
    }
  }

  Future<String> _fetch(http.Client client, Uri uri) async {
    final response =
        await client.send(http.Request('GET', uri)..followRedirects = false);
    if (response.statusCode != 200) throw const HttpException('Unavailable');
    final bytes = <int>[];
    await for (final chunk in response.stream) {
      if (bytes.length + chunk.length > 1024 * 1024) {
        throw const HttpException('Feed too large');
      }
      bytes.addAll(chunk);
    }
    return utf8.decode(bytes);
  }
}
