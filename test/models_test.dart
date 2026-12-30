import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/models/history_entry.dart';
import 'package:unitunes/models/search_models.dart';

void main() {
  group('SearchParams.query', () {
    test('is title plus artist', () {
      final p = SearchParams(
        title: 'Billie Jean',
        artist: 'Michael Jackson',
        type: ContentType.song,
      );
      expect(p.query, 'Billie Jean Michael Jackson');
    });

    test('skips missing and empty artist', () {
      for (final artist in [null, '']) {
        final p = SearchParams(
          title: 'Solo',
          artist: artist,
          type: ContentType.song,
        );
        expect(p.query, 'Solo');
      }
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

    test('old entries are not verified', () {
      expect(HistoryEntry.fromJson(entry.toJson()).verified, isFalse);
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
