import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/models/search_models.dart';
import 'package:unitunes/services/result_matcher.dart';

void main() {
  int? pick((String, String?) wanted, List<(String, String?)> found) {
    final match = bestMatch(
      SearchParams(title: wanted.$1, artist: wanted.$2, type: ContentType.song),
      [
        for (final (i, (title, artist)) in found.indexed)
          SearchResult(url: '$i', title: title, artist: artist),
      ],
    );
    return match == null ? null : int.parse(match.url);
  }

  test('skips other artists and songs', () {
    expect(
      pick(
        ('Billie Jean', 'Michael Jackson'),
        [
          ('Billie Jean', 'The Civil Wars'),
          ('Beat It', 'Michael Jackson'),
          ('Billie Jean', 'Michael Jackson'),
        ],
      ),
      2,
    );
    expect(pick(('Hello', 'Adele'), [('Hello', 'Lionel Richie')]), isNull);
    expect(
      pick(('Love', 'Lana Del Rey'), [('Love Song', 'Lana Del Rey')]),
      isNull,
    );
  });

  test('prefers the exact title', () {
    expect(
      pick(
        ('Levitating (feat. DaBaby)', 'Dua Lipa, DaBaby'),
        [('Levitating', 'Dua Lipa'), ('Levitating (feat. DaBaby)', 'Dua Lipa')],
      ),
      1,
    );
  });

  test('ignores accents, punctuation and remaster suffix', () {
    expect(pick(('Déjà Vu', 'Beyoncé'), [('Deja Vu', 'Beyonce')]), 0);
    expect(pick(("Don't Stop", 'A'), [('Don’t Stop', 'A')]), 0);
    expect(
      pick(
        ('Hey Jude', 'The Beatles'),
        [('Hey Jude - Remastered 2015', 'Beatles')],
      ),
      0,
    );
    expect(
      pick(
        ('The Boxer', 'Simon & Garfunkel'),
        [('The Boxer', 'Simon and Garfunkel')],
      ),
      0,
    );
  });

  test('youtube video titles', () {
    expect(
      pick(
        (
          'Rick Astley - Never Gonna Give You Up (Official Video)',
          'Rick Astley',
        ),
        [('Never Gonna Give You Up', 'Rick Astley')],
      ),
      0,
    );
  });

  test('accepts names in another script', () {
    expect(pick(('Lemon', '米津玄師'), [('Lemon', 'Kenshi Yonezu')]), 0);
    expect(pick(('晴る', 'ヨルシカ'), [('盗作', 'ヨルシカ')]), isNull);
  });

  test('accents and symbols in artist names', () {
    for (final (a, b) in [
      ('Dvořák', 'Dvorak'),
      ('Beyonce\u0301', 'Beyoncé'),
      ('Sơn Tùng M-TP', 'Son Tung M-TP'),
      ('P!nk', 'Pink'),
      (r'A$AP Rocky', 'ASAP Rocky'),
    ]) {
      expect(pick(('Song', a), [('Song', b)]), 0, reason: '$a / $b');
    }
  });

  test('rejects different titles', () {
    for (final (a, b) in [
      ('The Planets - Mars', 'The Planets - Venus'),
      ('Love Story', 'Love'),
      ('Diamond (Pts. 1-5)', 'Diamond (Pts. 6-9)'),
    ]) {
      expect(pick((a, 'X'), [(b, 'X')]), isNull, reason: '$a / $b');
    }
  });

  test('rejects karaoke and remixes', () {
    expect(pick(('Stay', 'X'), [('Stay (Karaoke Version)', 'X')]), isNull);
    expect(pick(('Stay', 'X'), [('Stay - Y Remix', 'X')]), isNull);
    expect(pick(('Stay (Y Remix)', 'X'), [('Stay - Y Remix', 'X')]), 0);
  });

  test('accepts missing brackets', () {
    expect(pick(('Sorry (I Ran)', 'X'), [('Sorry', 'X')]), 0);
  });

  test('artist from video title', () {
    expect(
      pick(
        ('Adele - Hello (Official Video)', 'Some Label'),
        [('Hello', 'Lionel Richie'), ('Hello', 'Adele')],
      ),
      1,
    );
  });
}
