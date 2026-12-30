import 'dart:convert';
import 'dart:ui';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';
import 'music_service.dart';

class TidalService implements MusicService {
  final String _token;

  static final _tidalUrlPattern = RegExp(
    r'(?:listen\.tidal\.com|tidal\.com(?:/browse)?)/(track|album|artist)/([a-zA-Z0-9-]+)(?:/\w+)?',
  );

  static const _apiBase = 'https://api.tidal.com/v1';
  static final _countryCode =
      PlatformDispatcher.instance.locale.countryCode ?? 'US';

  TidalService({String token = ''}) : _token = token;

  @override
  String get id => 'tidal';

  @override
  String get displayName => 'Tidal';

  @override
  Color get brandColor => const Color(0xFFFFFFFF);

  @override
  bool get canSearch => _token.isNotEmpty;

  @override
  bool detect(String text) {
    return _tidalUrlPattern.hasMatch(text);
  }

  @override
  Future<SearchParams?> parse(String text) async {
    final match = _tidalUrlPattern.firstMatch(text);
    if (match == null) return null;

    final type = ContentType.fromSegment(match.group(1)!);
    final og = ogMetaFrom(await fetchHtml(match.group(0)!));
    final title = og.title;
    if (title == null) return null;

    final sep = type == ContentType.artist ? -1 : title.indexOf(' - ');
    return SearchParams(
      title: sep == -1 ? title : title.substring(sep + 3),
      artist: sep == -1 ? null : title.substring(0, sep),
      imageUrl: og.image,
      type: type,
    );
  }

  @override
  Future<List<SearchResult>> search(SearchParams params) async {
    final segment = params.type.urlSegment;
    final titleKey = params.type == ContentType.artist ? 'name' : 'title';

    final uri = Uri.parse('$_apiBase/search/${segment}s').replace(
      queryParameters: {
        'query': params.query,
        'limit': '5',
        'countryCode': _countryCode,
      },
    );

    final response = await http
        .get(uri, headers: {'x-tidal-token': _token})
        .timeout(kRequestTimeout);

    if (response.statusCode != 200) {
      throw http.ClientException('Tidal search: status ${response.statusCode}');
    }

    final items = jsonDecode(response.body)['items'] as List? ?? [];
    return [
      for (final item in items)
        if (item case {'id': final Object id})
          if (item[titleKey] case final String title when title.isNotEmpty)
            SearchResult(
              url: 'https://tidal.com/browse/$segment/$id',
              title: title,
              artist: (item['artists'] as List?)
                  ?.map((a) => a['name'])
                  .join(', '),
            ),
    ];
  }
}
