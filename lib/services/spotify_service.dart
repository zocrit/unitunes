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

  static const _timeout = Duration(seconds: 10);

  SpotifyService({String clientId = '', String clientSecret = ''})
    : _spotifyApi =
          clientId.isEmpty || clientSecret.isEmpty
              ? null
              : SpotifyApi(SpotifyApiCredentials(clientId, clientSecret));

  @override
  String get id => 'spotify';

  @override
  String get displayName => 'Spotify';

  @override
  Color get brandColor => const Color(0xFF1DB954);

  @override
  bool detect(String text) {
    return _spotifyUrlPattern.hasMatch(text) ||
        _shortLinkPattern.hasMatch(text);
  }

  @override
  Future<SearchParams?> parse(String text) async {
    final resolved = await _resolveUrl(text);
    if (resolved == null) return null;

    final match = _spotifyUrlPattern.firstMatch(resolved);
    if (match == null) return null;

    final type = ContentType.fromSegment(match.group(1)!);
    final id = match.group(2)!;

    try {
      final scraped = _parseJsonLd(await fetchHtml(match.group(0)!), type);
      if (scraped != null) return scraped;
    } catch (e) {
      if (_spotifyApi == null) rethrow;
      debugPrint('Spotify scrape failed: $e');
    }

    return _spotifyApi == null ? null : _apiLookup(id, type);
  }

  @override
  Future<SearchResult?> search(SearchParams params) async {
    final api = _spotifyApi;
    if (api == null) {
      debugPrint('Spotify search: no credentials');
      return null;
    }
    final query = params.query;
    if (query.isEmpty) return null;

    final searchType = switch (params.type) {
      ContentType.song => SearchType.track,
      ContentType.album => SearchType.album,
      ContentType.artist => SearchType.artist,
    };

    final pages = await api.search
        .get(query, types: [searchType])
        .first()
        .timeout(_timeout);
    final items = pages.first.items;
    if (items == null || items.isEmpty) return null;

    final (id, name) = switch (items.first) {
      Track t => (t.id, t.name),
      AlbumSimple a => (a.id, a.name),
      Artist a => (a.id, a.name),
      _ => (null, null),
    };
    if (id == null) return null;

    return SearchResult(
      url: 'https://open.spotify.com/${params.type.urlSegment}/$id',
      title: name ?? query,
    );
  }

  Future<String?> _resolveUrl(String text) async {
    if (_spotifyUrlPattern.hasMatch(text)) return text;

    if (_shortLinkPattern.hasMatch(text)) {
      final shortUrl = _shortLinkPattern.firstMatch(text)!.group(0)!;
      final resolved = await _resolveShortLink(normalizeUrl(shortUrl));
      if (resolved != null && _spotifyUrlPattern.hasMatch(resolved)) {
        return resolved;
      }
    }

    return null;
  }

  SearchParams? _parseJsonLd(String html, ContentType type) {
    final match = _jsonLdPattern.firstMatch(html);
    if (match == null) return null;

    try {
      var data = jsonDecode(match.group(1)!);
      if (data is List) data = data.first;
      if (data is! Map) return null;
      final name = data['name'] as String?;
      if (name == null) return null;

      final description = data['description'] as String? ?? '';
      final imageUrl = ogMetaFrom(html).image;

      return switch (type) {
        ContentType.song => SearchParams(
          name: name,
          artist: _extractArtistFromDescription(description, afterIndex: 0),
          imageUrl: imageUrl,
          type: type,
        ),
        ContentType.album => SearchParams(
          album: name,
          artist: _extractArtistFromDescription(description, afterIndex: 1),
          imageUrl: imageUrl,
          type: type,
        ),
        ContentType.artist => SearchParams(
          artist: name,
          imageUrl: imageUrl,
          type: type,
        ),
      };
    } catch (e) {
      debugPrint('Failed to parse Spotify JSON-LD: $e');
      return null;
    }
  }

  String? _extractArtistFromDescription(
    String description, {
    required int afterIndex,
  }) {
    final parts = description.split('·').map((s) => s.trim()).toList();
    final artistIndex = afterIndex + 1;
    if (parts.length > artistIndex) {
      final artist = parts[artistIndex];
      if (artist.isNotEmpty) return artist;
    }
    return null;
  }

  Future<SearchParams> _apiLookup(String id, ContentType type) async {
    switch (type) {
      case ContentType.song:
        final track = await _spotifyApi!.tracks.get(id).timeout(_timeout);
        return SearchParams(
          name: track.name,
          album: track.album?.name,
          artist: track.artists?.firstOrNull?.name,
          imageUrl: track.album?.images?.firstOrNull?.url,
          type: ContentType.song,
        );
      case ContentType.artist:
        final artist = await _spotifyApi!.artists.get(id).timeout(_timeout);
        return SearchParams(
          artist: artist.name,
          imageUrl: artist.images?.firstOrNull?.url,
          type: ContentType.artist,
        );
      case ContentType.album:
        final album = await _spotifyApi!.albums.get(id).timeout(_timeout);
        return SearchParams(
          album: album.name,
          artist: album.artists?.firstOrNull?.name,
          imageUrl: album.images?.firstOrNull?.url,
          type: ContentType.album,
        );
    }
  }

  static Future<String?> _resolveShortLink(String url) async {
    final client = http.Client();
    try {
      var current = url;
      for (var i = 0; i < 10; i++) {
        final request = http.Request('GET', Uri.parse(current))
          ..followRedirects = false;
        final response = await client.send(request).timeout(_timeout);
        final location = response.headers['location'];
        if (location == null) return null;
        final next = Uri.parse(current).resolve(location).toString();
        if (_spotifyUrlPattern.hasMatch(next)) return next;
        current = next;
      }
      debugPrint('Spotify short link: too many redirects');
      return null;
    } finally {
      client.close();
    }
  }
}
