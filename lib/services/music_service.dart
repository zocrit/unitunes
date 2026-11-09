import 'dart:ui';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';

abstract class MusicService {
  String get id;
  String get displayName;
  Color get brandColor;

  bool detect(String text);
  Future<SearchParams?> parse(String text);
  Future<SearchResult?> search(SearchParams params);
}

extension MusicServiceLookup on List<MusicService> {
  MusicService? byId(String id) => where((s) => s.id == id).firstOrNull;

  String displayNameFor(String id) => byId(id)?.displayName ?? id;

  Color? colorFor(String id) => byId(id)?.brandColor;
}

const kBrowserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';

String normalizeUrl(String url) =>
    url.startsWith('http') ? url : 'https://$url';

Future<String> fetchHtml(String url) async {
  final response = await http
      .get(
        Uri.parse(normalizeUrl(url)),
        headers: {'User-Agent': kBrowserUserAgent},
      )
      .timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) {
    throw http.ClientException('status ${response.statusCode} for $url');
  }
  return response.body;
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
