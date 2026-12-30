import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/services/spotify_service.dart';
import 'package:unitunes/services/tidal_service.dart';
import 'package:unitunes/services/youtube_music_service.dart';

void main() {
  group('Spotify', () {
    final spotify = SpotifyService();

    test('detects track, album and artist links', () {
      expect(
        spotify.detect(
          'https://open.spotify.com/track/4cOdK2wGLETKBW3PvgPWqT?si=x',
        ),
        isTrue,
      );
      expect(
        spotify.detect('open.spotify.com/album/4aawyAB9vmqN3uQ7FjRGTy'),
        isTrue,
      );
      expect(
        spotify.detect(
          'https://open.spotify.com/artist/0gxyHStUsqpMadRV0Di1Qt',
        ),
        isTrue,
      );
    });

    test('detects localized and short links', () {
      expect(
        spotify.detect(
          'https://open.spotify.com/intl-it/track/4cOdK2wGLETKBW3PvgPWqT',
        ),
        isTrue,
      );
      expect(
        spotify.detect(
          'https://open.spotify.com/intl-pt-BR/album/4aawyAB9vmqN3uQ7FjRGTy',
        ),
        isTrue,
      );
      expect(spotify.detect('https://spotify.link/abcDEF123'), isTrue);
      expect(spotify.detect('spotify.link/abcDEF123'), isTrue);
    });

    test('ignores playlists and other sites', () {
      expect(
        spotify.detect(
          'https://open.spotify.com/playlist/37i9dQZF1DXcBWIGoYBM5M',
        ),
        isFalse,
      );
      expect(
        spotify.detect('https://music.youtube.com/watch?v=dQw4w9WgXcQ'),
        isFalse,
      );
    });
  });

  group('YouTube Music', () {
    final ytm = YoutubeMusicService();

    test('detects songs, albums, playlists and channels', () {
      expect(
        ytm.detect('https://music.youtube.com/watch?v=dQw4w9WgXcQ&si=abc'),
        isTrue,
      );
      expect(
        ytm.detect('https://music.youtube.com/browse/MPREb_4pL8gzRtw1p'),
        isTrue,
      );
      expect(
        ytm.detect(
          'https://music.youtube.com/playlist?list=OLAK5uy_nMr9h2VlS-2PULNz3M3XVXQj_P3C2bqaY',
        ),
        isTrue,
      );
      expect(
        ytm.detect(
          'https://music.youtube.com/channel/UCuAXFkgsw1L7xaCfnd5JJOw',
        ),
        isTrue,
      );
    });

    test('detects songs with other params first', () {
      expect(
        ytm.detect(
          'https://music.youtube.com/watch?list=RDAMVMx&v=dQw4w9WgXcQ',
        ),
        isTrue,
      );
      expect(ytm.detect('music.youtube.com/watch?v=dQw4w9WgXcQ'), isTrue);
      expect(ytm.detect('https://music.youtube.com/watch?list=x'), isFalse);
    });

    test('ignores plain youtube links and non-album playlists', () {
      expect(
        ytm.detect('https://www.youtube.com/watch?v=dQw4w9WgXcQ'),
        isFalse,
      );
      expect(ytm.detect('https://youtu.be/dQw4w9WgXcQ'), isFalse);
      expect(
        ytm.detect(
          'https://music.youtube.com/playlist?list=PLrAXtmErZgOeiKm4sgNOknGvNjby9efdf',
        ),
        isFalse,
      );
      expect(
        ytm.detect(
          'https://music.youtube.com/browse/VLPLrAXtmErZgOeiKm4sgNOknGvNjby9efdf',
        ),
        isFalse,
      );
    });
  });

  group('Tidal', () {
    final tidal = TidalService();

    test('detects old and new url shapes', () {
      expect(tidal.detect('https://tidal.com/browse/track/1781887'), isTrue);
      expect(tidal.detect('https://tidal.com/track/1781887/u'), isTrue);
      expect(
        tidal.detect('https://tidal.com/album/renaissance/251380836'),
        isTrue,
      );
      expect(tidal.detect('https://listen.tidal.com/artist/606'), isTrue);
    });

    test('ignores other tidal pages', () {
      expect(tidal.detect('https://tidal.com/browse/playlist/abc'), isFalse);
      expect(tidal.detect('https://tidal.com/'), isFalse);
    });
  });
}
