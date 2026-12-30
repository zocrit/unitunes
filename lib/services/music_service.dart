import 'dart:convert';
import 'dart:ui';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';

abstract class MusicService {
  String get id;
  String get displayName;
  Color get brandColor;

  bool get canSearch;

  bool detect(String text);
  Future<SearchParams?> parse(String text);
  Future<List<SearchResult>> search(SearchParams params);
}

extension MusicServiceLookup on List<MusicService> {
  MusicService? byId(String id) => where((s) => s.id == id).firstOrNull;

  String displayNameFor(String id) => byId(id)?.displayName ?? id;

  Color? colorFor(String id) => byId(id)?.brandColor;
}

const kRequestTimeout = Duration(seconds: 10);

const kBrowserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';

String normalizeUrl(String url) =>
    url.startsWith('http') ? url : 'https://$url';

final _urlPattern = RegExp(r'https?://\S+');
final _trailingPunctuation = RegExp(r'''[.,;:!?)\]}'"]+$''');

String cleanLink(String text) {
  final raw = _urlPattern
      .firstMatch(text)
      ?.group(0)
      ?.replaceFirst(_trailingPunctuation, '');
  if (raw == null) return text.trim();
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.queryParameters.containsKey('si')) return raw;
  final params = Map.of(uri.queryParameters)..remove('si');
  return Uri(
    scheme: uri.scheme,
    host: uri.host,
    path: uri.path,
    queryParameters: params.isEmpty ? null : params,
  ).toString();
}

Future<String> fetchHtml(String url) async {
  final response = await http
      .get(
        Uri.parse(normalizeUrl(url)),
        headers: {'User-Agent': kBrowserUserAgent},
      )
      .timeout(kRequestTimeout);
  if (response.statusCode != 200) {
    throw http.ClientException('status ${response.statusCode} for $url');
  }
  // not response.body, Tidal sends no charset
  return utf8.decode(response.bodyBytes, allowMalformed: true);
}

final _metaContent = RegExp(r'''content=(["'])(.*?)\1''');

typedef OgMeta = ({String? title, String? description, String? image});

OgMeta ogMetaFrom(String html) => (
  title: _og(html, 'title'),
  description: _og(html, 'description'),
  image: _og(html, 'image'),
);

String? _og(String html, String property) {
  final tag = RegExp(
    '<meta[^>]*property=["\']og:$property["\'][^>]*>',
  ).firstMatch(html)?.group(0);
  final raw = tag == null ? null : _metaContent.firstMatch(tag)?.group(2);
  return raw == null ? null : unescapeHtml(raw);
}

final _entity = RegExp(r'&(#x[0-9a-fA-F]+|#\d+|amp|lt|gt|quot|apos|nbsp);');

String unescapeHtml(String text) => text.replaceAllMapped(_entity, (m) {
  final e = m.group(1)!;
  if (e.startsWith('#')) {
    final hex = e.startsWith('#x');
    final code = int.tryParse(e.substring(hex ? 2 : 1), radix: hex ? 16 : 10);
    if (code == null || code > 0x10FFFF) return m.group(0)!;
    return String.fromCharCode(code);
  }
  return const {
    'amp': '&',
    'lt': '<',
    'gt': '>',
    'quot': '"',
    'apos': "'",
    'nbsp': '\u00a0',
  }[e]!;
});
