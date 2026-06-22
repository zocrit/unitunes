import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';
import 'music_service.dart';

class TidalService implements MusicService {
  static final _tidalUrlPattern = RegExp(
    r'(?:listen\.tidal\.com|tidal\.com(?:/browse)?)/(track|album|artist)/([a-zA-Z0-9-]+)(?:/\w+)?',
  );

  static const _apiBase = 'https://api.tidal.com/v1';
  static const _token = String.fromEnvironment(
    'TIDAL_TOKEN',
    defaultValue: '',
  );
  static final _countryCode =
      PlatformDispatcher.instance.locale.countryCode ?? 'US';

  @override
  String get id => 'tidal';

  @override
  String get displayName => 'Tidal';

  @override
  Color get brandColor => const Color(0xFFFFFFFF);

  @override
  bool detect(String text) {
    return _tidalUrlPattern.hasMatch(text);
  }

  @override
  Future<SearchParams?> parse(String text) async {
    final match = _tidalUrlPattern.firstMatch(text);
    if (match == null) return null;

    final type = switch (match.group(1)!) {
      'track' => ContentType.song,
      'album' => ContentType.album,
      'artist' => ContentType.artist,
      _ => null,
    };
    if (type == null) return null;

    final html = await fetchHtml(match.group(0)!);
    if (html == null) return null;
    final og = ogMetaFrom(html);
    final title = og.title;
    if (title == null) return null;

    if (type == ContentType.artist) {
      return SearchParams(artist: title, imageUrl: og.image, type: type);
    }

    final sep = title.indexOf(' - ');
    final artist = sep == -1 ? null : title.substring(0, sep);
    final name = sep == -1 ? title : title.substring(sep + 3);
    return SearchParams(
      name: type == ContentType.song ? name : null,
      album: type == ContentType.album ? name : null,
      artist: artist,
      imageUrl: og.image,
      type: type,
    );
  }

  @override
  Future<SearchResult?> search(SearchParams params) async {
    if (_token.isEmpty) {
      debugPrint('Tidal search: no key');
      return null;
    }

    final (segment, titleKey) = switch (params.type) {
      ContentType.song => ('track', 'title'),
      ContentType.album => ('album', 'title'),
      ContentType.artist => ('artist', 'name'),
    };

    final uri = Uri.parse('$_apiBase/search/${segment}s').replace(
      queryParameters: {
        'query': params.query,
        'limit': '1',
        'countryCode': _countryCode,
      },
    );

    final response = await http
        .get(uri, headers: {'x-tidal-token': _token})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw http.ClientException('Tidal search: status ${response.statusCode}');
    }

    final items = jsonDecode(response.body)['items'] as List? ?? [];
    final item = items.firstOrNull;
    final id = item?['id'];
    final title = item?[titleKey] as String?;
    if (id == null || title == null || title.isEmpty) return null;
    return SearchResult(url: 'https://tidal.com/browse/$segment/$id', title: title);
  }
}
