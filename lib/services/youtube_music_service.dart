import 'dart:convert';
import 'dart:ui';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';
import 'music_service.dart';

class YoutubeMusicService implements MusicService {
  static const _searchUrl = 'https://music.youtube.com/youtubei/v1/search';
  static final _urlPattern = RegExp(r'music\.youtube\.com/\S+');

  static final _clientVersion = () {
    final now = DateTime.now().toUtc();
    final date =
        '${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    return '1.$date.01.00';
  }();

  @override
  String get id => 'youtube_music';

  @override
  String get displayName => 'YouTube Music';

  @override
  Color get brandColor => const Color(0xFFFF0000);

  @override
  bool get canSearch => true;

  @override
  bool detect(String text) => _match(text) != null;

  static (ContentType, String)? _match(String text) {
    final link = _urlPattern.firstMatch(text)?.group(0);
    final uri = link == null ? null : Uri.tryParse('https://$link');
    if (uri == null) return null;

    const base = 'https://music.youtube.com';
    return switch (uri.pathSegments) {
      ['watch'] => switch (uri.queryParameters['v']) {
        final v? when v.isNotEmpty => (ContentType.song, '$base/watch?v=$v'),
        _ => null,
      },
      ['playlist'] => switch (uri.queryParameters['list']) {
        final list? when list.startsWith('OLAK5uy_') => (
          ContentType.album,
          '$base/playlist?list=$list',
        ),
        _ => null,
      },
      ['browse', final id] when id.startsWith('MPREb_') => (
        ContentType.album,
        '$base/browse/$id',
      ),
      ['channel', final id] when id.isNotEmpty => (
        ContentType.artist,
        '$base/channel/$id',
      ),
      _ => null,
    };
  }

  @override
  Future<SearchParams?> parse(String text) async {
    final match = _match(text);
    if (match == null) return null;
    final (type, url) = match;

    final og = ogMetaFrom(await fetchHtml(url));
    final title = og.title;
    if (title == null) return null;

    return SearchParams(
      title: title,
      artist: switch (type) {
        ContentType.song => og.description,
        // "Album • Eminem"
        ContentType.album => og.description?.split('•').last.trim(),
        ContentType.artist => null,
      },
      imageUrl: og.image,
      type: type,
    );
  }

  @override
  Future<List<SearchResult>> search(SearchParams params) async {
    final response = await http
        .post(
          Uri.parse(_searchUrl),
          headers: {
            'Content-Type': 'application/json',
            'User-Agent': kBrowserUserAgent,
          },
          body: jsonEncode({
            'context': {
              'client': {
                'clientName': 'WEB_REMIX',
                'clientVersion': _clientVersion,
              },
            },
            'query': params.query,
            'params': switch (params.type) {
              ContentType.song => 'EgWKAQIIAWoKEAoQAxAEEAkQBQ%3D%3D',
              ContentType.album => 'EgWKAQIYAWoKEAoQAxAEEAkQBQ%3D%3D',
              ContentType.artist => 'EgWKAQIgAWoKEAoQAxAEEAkQBQ%3D%3D',
            },
          }),
        )
        .timeout(kRequestTimeout);

    if (response.statusCode != 200) {
      throw http.ClientException(
        'YT Music search: status ${response.statusCode}',
      );
    }

    return _results(jsonDecode(response.body), params.type);
  }

  List<SearchResult> _results(Map<String, dynamic> data, ContentType type) {
    final List? sections =
        data['contents']?['tabbedSearchResultsRenderer']?['tabs']?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents'];

    return [
      for (final section in sections ?? [])
        for (final item in section['musicShelfRenderer']?['contents'] ?? [])
          ?_parseItem(item, type),
    ];
  }

  SearchResult? _parseItem(Map<String, dynamic> item, ContentType type) {
    final renderer = item['musicResponsiveListItemRenderer'];
    if (renderer == null) return null;

    String? url;
    if (type == ContentType.song) {
      final videoId =
          renderer['overlay']?['musicItemThumbnailOverlayRenderer']?['content']?['musicPlayButtonRenderer']?['playNavigationEndpoint']?['watchEndpoint']?['videoId'];
      if (videoId != null) url = 'https://music.youtube.com/watch?v=$videoId';
    } else {
      final browseId =
          renderer['navigationEndpoint']?['browseEndpoint']?['browseId'];
      if (browseId != null) {
        url = type == ContentType.album
            ? 'https://music.youtube.com/browse/$browseId'
            : 'https://music.youtube.com/channel/$browseId';
      }
    }

    final columns = [
      for (final col in renderer['flexColumns'] as List? ?? [])
        _columnText(col['musicResponsiveListItemFlexColumnRenderer']),
    ];
    final title = columns.firstOrNull;
    if (url == null || title == null || title.isEmpty) return null;

    // "Artist • Album • 4:55" or "Album • Artist • 2017"
    final details = columns.elementAtOrNull(1)?.split(' • ');
    return SearchResult(
      url: url,
      title: title,
      artist: switch (type) {
        ContentType.song => details?.first,
        ContentType.album => details?.elementAtOrNull(1),
        ContentType.artist => null,
      },
    );
  }

  static String _columnText(dynamic column) =>
      [for (final run in column?['text']?['runs'] ?? []) run['text']].join();
}
