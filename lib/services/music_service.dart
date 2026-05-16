import 'dart:ui';
import 'package:http/http.dart' as http;
import '../models/search_models.dart';

abstract class MusicService {
  String get id;
  String get displayName;
  Color get brandColor;

  bool detect(String text);
  Future<SearchParams?> parse(String text);
  Future<SearchResult> search(SearchParams params);
}

extension MusicServiceLookup on List<MusicService> {
  String displayNameFor(String id) =>
      where((s) => s.id == id).firstOrNull?.displayName ?? id;

  Color? colorFor(String id) =>
      where((s) => s.id == id).firstOrNull?.brandColor;
}

const kBrowserUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36';

String normalizeUrl(String url) => url.startsWith('http') ? url : 'https://$url';

Future<String?> fetchHtml(String url) async {
  final response = await http.get(
    Uri.parse(normalizeUrl(url)),
    headers: {'User-Agent': kBrowserUserAgent},
  ).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) return null;
  return response.body;
}

final _ogTitle = RegExp(r'<meta\s+property="og:title"\s+content="([^"]*)"');
final _ogDesc = RegExp(
  r'<meta\s+property="og:description"\s+content="([^"]*)"',
);
final _ogImage = RegExp(r'<meta\s+property="og:image"\s+content="([^"]*)"');

typedef OgMeta = ({String? title, String? description, String? image});

OgMeta ogMetaFrom(String html) => (
  title: _ogTitle.firstMatch(html)?.group(1),
  description: _ogDesc.firstMatch(html)?.group(1),
  image: _ogImage.firstMatch(html)?.group(1),
);
