import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/models/history_entry.dart';
import 'package:unitunes/models/search_models.dart';

void main() {
  group('SearchParams.query', () {
    test('song is name plus artist', () {
      final p = SearchParams(
        name: 'Billie Jean',
        artist: 'Michael Jackson',
        type: ContentType.song,
      );
      expect(p.query, 'Billie Jean Michael Jackson');
    });

    test('album ignores name, artist ignores album', () {
      expect(
        SearchParams(
          name: 'x',
          album: 'Thriller',
          artist: 'MJ',
          type: ContentType.album,
        ).query,
        'Thriller MJ',
      );
      expect(
        SearchParams(
          album: 'Thriller',
          artist: 'MJ',
          type: ContentType.artist,
        ).query,
        'MJ',
      );
    });

    test('skips missing and empty parts', () {
      expect(
        SearchParams(name: 'Solo', artist: '', type: ContentType.song).query,
        'Solo',
      );
    });
  });

  test('ContentType maps url segments both ways', () {
    for (final t in ContentType.values) {
      expect(ContentType.fromSegment(t.urlSegment), t);
    }
    expect(ContentType.fromSegment('track'), ContentType.song);
  });

  group('HistoryEntry', () {
    final entry = HistoryEntry(
      title: 'Billie Jean',
      sourceUrl: 'https://tidal.com/track/1781887',
      targetUrl: 'https://open.spotify.com/track/5ChkMS8OtdzJeqyybCc9R5',
      sourceId: 'tidal',
      targetId: 'spotify',
      timestamp: DateTime.utc(2026, 5, 1, 12),
      imageUrl: 'https://resources.tidal.com/images/x/640x640.jpg',
      artist: 'Michael Jackson',
    );

    test('survives a json round trip', () {
      final back = HistoryEntry.fromJson(entry.toJson());
      expect(back.title, entry.title);
      expect(back.sourceUrl, entry.sourceUrl);
      expect(back.targetUrl, entry.targetUrl);
      expect(back.sourceId, entry.sourceId);
      expect(back.targetId, entry.targetId);
      expect(back.timestamp, entry.timestamp);
      expect(back.imageUrl, entry.imageUrl);
      expect(back.artist, entry.artist);
    });

    test('reads entries written before the type field was dropped', () {
      final json = entry.toJson()..['type'] = 'song';
      expect(HistoryEntry.fromJson(json).title, 'Billie Jean');
    });

    test('displayTitle only appends the artist when there is one', () {
      expect(entry.displayTitle, 'Billie Jean - Michael Jackson');
      expect(
        HistoryEntry.fromJson(entry.toJson()..remove('artist')).displayTitle,
        'Billie Jean',
      );
    });
  });
}
