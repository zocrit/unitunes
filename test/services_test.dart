import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:unitunes/models/search_models.dart';
import 'package:unitunes/services/music_service.dart';
import 'package:unitunes/services/spotify_service.dart';
import 'package:unitunes/services/tidal_service.dart';
import 'package:unitunes/services/youtube_music_service.dart';

String fixture(String name) => File('test/fixtures/$name').readAsStringSync();

Future<T> withResponse<T>(
  Future<T> Function() body,
  http.Response Function(http.Request) respond,
) => http.runWithClient(body, () => MockClient((r) async => respond(r)));

http.Response json(String body) => http.Response.bytes(
  utf8.encode(body),
  200,
  headers: {'content-type': 'application/json'},
);

void main() {
  group('parse', () {
    Future<(String, String?)> parse(
      MusicService service,
      String url,
      String page, {
      String contentType = 'text/html; charset=utf-8',
    }) async {
      final params = await withResponse(
        () => service.parse(url),
        (_) => http.Response.bytes(
          utf8.encode(fixture(page)),
          200,
          headers: {'content-type': contentType},
        ),
      );
      expect(params!.imageUrl, startsWith('https://'));
      return (params.title, params.artist);
    }

    test('Spotify pages', () async {
      final spotify = SpotifyService();
      const base = 'https://open.spotify.com';
      expect(await parse(spotify, '$base/track/x1', 'spotify_track.html'), (
        'Never Gonna Give You Up',
        'Rick Astley',
      ));
      expect(await parse(spotify, '$base/album/x1', 'spotify_album.html'), (
        'Global Warming',
        'Pitbull',
      ));
      expect(await parse(spotify, '$base/artist/x1', 'spotify_artist.html'), (
        'Rick Astley',
        null,
      ));
    });

    test('Tidal pages without charset', () async {
      expect(
        await parse(
          TidalService(),
          'https://tidal.com/album/251380836',
          'tidal_album.html',
          contentType: 'text/html',
        ),
        ('RENAISSANCE', 'Beyoncé'),
      );
    });

    test('YouTube Music pages', () async {
      final ytm = YoutubeMusicService();
      const base = 'https://music.youtube.com';
      expect(await parse(ytm, '$base/watch?v=x', 'youtube_song.html'), (
        'Never Gonna Give You Up',
        'Rick Astley',
      ));
      expect(await parse(ytm, '$base/browse/MPREb_x', 'youtube_album.html'), (
        'Revival',
        'Eminem',
      ));
    });
  });

  group('search', () {
    final song = SearchParams(
      title: 'Billie Jean',
      artist: 'Michael Jackson',
      type: ContentType.song,
    );

    test('YouTube Music songs', () async {
      final ytm = YoutubeMusicService();
      final songs = await withResponse(
        () => ytm.search(song),
        (_) => json(fixture('youtube_search_song.json')),
      );
      expect(songs, hasLength(4));
      expect(songs.first.title, 'Billie Jean');
      expect(songs.first.artist, 'Michael Jackson');
      expect(songs.first.url, startsWith('https://music.youtube.com/watch?v='));
    });

    test('YouTube Music albums', () async {
      final albums = await withResponse(
        () => YoutubeMusicService().search(
          SearchParams(title: 'Revival', type: ContentType.album),
        ),
        (_) => json(fixture('youtube_search_album.json')),
      );
      expect(albums.first.artist, 'Eminem');
      expect(
        albums.first.url,
        'https://music.youtube.com/browse/MPREb_4pL8gzRtw1p',
      );
    });

    test('Tidal skips items without id', () async {
      final results = await withResponse(
        () => TidalService(token: 'token').search(song),
        (request) {
          expect(request.headers['x-tidal-token'], 'token');
          return json(
            '{"items": [{"title": "no id"}, {"id": 1781887, "title": "Billie Jean",'
            ' "artists": [{"name": "Michael Jackson"}]}]}',
          );
        },
      );
      expect(results.single.url, 'https://tidal.com/browse/track/1781887');
      expect(results.single.artist, 'Michael Jackson');
    });

    test('throws on non-200', () {
      expect(
        withResponse(
          () => TidalService(token: 'token').search(song),
          (_) => http.Response('', 401),
        ),
        throwsA(isA<http.ClientException>()),
      );
    });

    test('Spotify limit is at most 10', () async {
      final results = await withResponse(
        () => SpotifyService(clientId: 'id', clientSecret: 's').search(song),
        (request) {
          if (request.url.host == 'accounts.spotify.com') {
            return json(
              '{"access_token": "t", "token_type": "Bearer", "expires_in": 3600}',
            );
          }
          final limit = int.parse(request.url.queryParameters['limit']!);
          expect(limit, inInclusiveRange(1, 10));
          return json(
            '{"tracks": {"href": "", "limit": 5, "offset": 0, "total": 1,'
            ' "items": [{"type": "track", "id": "abc", "name": "Billie Jean",'
            ' "artists": [{"name": "Michael Jackson"}]}]}}',
          );
        },
      );
      expect(results.single.url, 'https://open.spotify.com/track/abc');
      expect(results.single.artist, 'Michael Jackson');
    });
  });
}
