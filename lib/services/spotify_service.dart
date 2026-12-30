import 'dart:convert';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:spotify/spotify.dart';
import '../models/search_models.dart';
import 'music_service.dart';

class SpotifyService implements MusicService {
  final SpotifyApi? _spotifyApi;

  static final _spotifyUrlPattern = RegExp(
    r'(?:https?://)?open\.spotify\.com/(?:intl-[a-z]+(?:-[a-zA-Z]+)?/)?(track|artist|album)/([a-zA-Z0-9]+)',
  );
  static final _shortLinkPattern = RegExp(
    r'(?:https?://)?spotify\.link/[a-zA-Z0-9]+',
  );
  static final _jsonLdPattern = RegExp(
    r'<script\s+type="application/ld\+json">\s*(.*?)\s*</script>',
    dotAll: true,
  );

  SpotifyService({String clientId = '', String clientSecret = ''})
    : _spotifyApi = clientId.isEmpty || clientSecret.isEmpty
          ? null
          : SpotifyApi(SpotifyApiCredentials(clientId, clientSecret));

  @override
  String get id => 'spotify';

  @override
  String get displayName => 'Spotify';

  @override
  Color get brandColor => const Color(0xFF1DB954);

  @override
  bool get canSearch => _spotifyApi != null;

  @override
  bool detect(String text) {
    return _spotifyUrlPattern.hasMatch(text) ||
        _shortLinkPattern.hasMatch(text);
  }

  @override
  Future<SearchParams?> parse(String text) async {
    final match =
        _spotifyUrlPattern.firstMatch(text) ?? await _resolveShortLink(text);
    if (match == null) return null;

    final type = ContentType.fromSegment(match.group(1)!);
    final id = match.group(2)!;

    try {
      final scraped = _parsePage(await fetchHtml(match.group(0)!), type);
      if (scraped != null) return scraped;
    } catch (e) {
      if (_spotifyApi == null) rethrow;
      debugPrint('Spotify scrape failed: $e');
    }

    return _spotifyApi == null ? null : _apiLookup(id, type);
  }

  @override
  Future<List<SearchResult>> search(SearchParams params) async {
    final searchType = switch (params.type) {
      ContentType.song => SearchType.track,
      ContentType.album => SearchType.album,
      ContentType.artist => SearchType.artist,
    };

    // max is 10
    final pages = await _spotifyApi!.search
        .get(params.query, types: [searchType])
        .first(5)
        .timeout(kRequestTimeout);

    return [
      for (final item in pages.firstOrNull?.items ?? const [])
        ?_toResult(item, params.type),
    ];
  }

  static SearchResult? _toResult(Object? item, ContentType type) {
    final (id, name, artists) = switch (item) {
      Track t => (t.id, t.name, t.artists),
      AlbumSimple a => (a.id, a.name, a.artists),
      Artist a => (a.id, a.name, null),
      _ => (null, null, null),
    };
    if (id == null || name == null) return null;
    return SearchResult(
      url: 'https://open.spotify.com/${type.urlSegment}/$id',
      title: name,
      artist: _joinNames(artists),
    );
  }

  static String? _joinNames(List<ArtistSimple>? artists) =>
      artists?.map((a) => a.name).nonNulls.join(', ');

  SearchParams? _parsePage(String html, ContentType type) {
    final match = _jsonLdPattern.firstMatch(html);
    if (match == null) return null;

    try {
      var data = jsonDecode(match.group(1)!);
      if (data is List) data = data.first;
      if (data is! Map) return null;
      final name = data['name'] as String?;
      if (name == null) return null;

      final og = ogMetaFrom(html);
      return SearchParams(
        title: name,
        // "Rick Astley · Whenever You Need Somebody · Song · 1987"
        artist: type == ContentType.artist
            ? null
            : og.description?.split(' · ').first.trim(),
        imageUrl: og.image,
        type: type,
      );
    } catch (e) {
      debugPrint('Failed to parse Spotify JSON-LD: $e');
      return null;
    }
  }

  Future<SearchParams?> _apiLookup(String id, ContentType type) async {
    final api = _spotifyApi!;
    final (name, artists, images) = switch (type) {
      ContentType.song =>
        await api.tracks
            .get(id)
            .timeout(kRequestTimeout)
            .then((t) => (t.name, t.artists, t.album?.images)),
      ContentType.album =>
        await api.albums
            .get(id)
            .timeout(kRequestTimeout)
            .then((a) => (a.name, a.artists, a.images)),
      ContentType.artist =>
        await api.artists
            .get(id)
            .timeout(kRequestTimeout)
            .then((a) => (a.name, null, a.images)),
    };
    if (name == null) return null;
    return SearchParams(
      title: name,
      artist: _joinNames(artists),
      imageUrl: images?.firstOrNull?.url,
      type: type,
    );
  }

  static Future<RegExpMatch?> _resolveShortLink(String text) async {
    final shortUrl = _shortLinkPattern.firstMatch(text)?.group(0);
    if (shortUrl == null) return null;

    final client = http.Client();
    try {
      var current = normalizeUrl(shortUrl);
      for (var i = 0; i < 10; i++) {
        final request = http.Request('GET', Uri.parse(current))
          ..followRedirects = false;
        final response = await client.send(request).timeout(kRequestTimeout);
        final location = response.headers['location'];
        if (location == null) return null;
        final next = Uri.parse(current).resolve(location).toString();
        final match = _spotifyUrlPattern.firstMatch(next);
        if (match != null) return match;
        current = next;
      }
      debugPrint('Spotify short link: too many redirects');
      return null;
    } finally {
      client.close();
    }
  }
}
