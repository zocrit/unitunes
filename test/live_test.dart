@Tags(['live'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/services/music_service.dart';
import 'package:unitunes/services/result_matcher.dart';
import 'package:unitunes/services/spotify_service.dart';
import 'package:unitunes/services/tidal_service.dart';
import 'package:unitunes/services/youtube_music_service.dart';

void main() {
  final cases = <(MusicService, String, String, String?)>[
    (
      SpotifyService(),
      'https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT',
      'Never Gonna Give You Up',
      'Rick Astley',
    ),
    (
      SpotifyService(),
      'https://open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy',
      'Global Warming',
      'Pitbull',
    ),
    (
      SpotifyService(),
      'https://open.spotify.com/artist/0gxyHStUsqpMadRV0Di1Qt',
      'Rick Astley',
      null,
    ),
    (
      TidalService(),
      'https://tidal.com/album/251380836',
      'RENAISSANCE',
      'Beyoncé',
    ),
    (
      TidalService(),
      'https://tidal.com/track/1781887',
      'Billie Jean',
      'Michael Jackson',
    ),
    (
      YoutubeMusicService(),
      'https://music.youtube.com/watch?v=dQw4w9WgXcQ',
      'Never Gonna Give You Up',
      'Rick Astley',
    ),
    (
      YoutubeMusicService(),
      'https://music.youtube.com/browse/MPREb_4pL8gzRtw1p',
      'Revival',
      'Eminem',
    ),
  ];

  for (final (service, url, title, artist) in cases) {
    test(url, () async {
      final params = await service.parse(url);
      expect((params?.title, params?.artist), (title, artist));
    });
  }

  test('YouTube Music search', () async {
    final params = await SpotifyService().parse(cases.first.$2);
    final match = bestMatch(
      params!,
      await YoutubeMusicService().search(params),
    );
    expect(match?.artist, 'Rick Astley');
  });
}
