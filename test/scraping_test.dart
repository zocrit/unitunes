import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/services/music_service.dart';

void main() {
  test('unescapeHtml handles named and numeric entities', () {
    expect(
      unescapeHtml(
        'Simon &amp; Garfunkel&#39;s &quot;Sounds&quot; &#x2019; &nbsp;x &bogus;',
      ),
      'Simon & Garfunkel\'s "Sounds" \u2019 \u00a0x &bogus;',
    );
  });

  test('unescapeHtml leaves impossible code points alone', () {
    expect(
      unescapeHtml('a &#99999999999; b &#x110000; c'),
      'a &#99999999999; b &#x110000; c',
    );
  });

  test('ogMetaFrom pulls title, description and image, decoded', () {
    const html = '''
      <html><head>
      <meta property="og:title" content="The Sounds of Silence">
      <meta property="og:description" content="Simon &amp; Garfunkel"/>
      <meta property="og:image" content="https://i.ytimg.com/vi/x/maxresdefault.jpg">
      </head></html>''';
    final og = ogMetaFrom(html);
    expect(og.title, 'The Sounds of Silence');
    expect(og.description, 'Simon & Garfunkel');
    expect(og.image, 'https://i.ytimg.com/vi/x/maxresdefault.jpg');
  });

  test('ogMetaFrom handles content before property and single quotes', () {
    const html =
        "<meta content='Thriller' property='og:title'>"
        '<meta property="og:image:width" content="640">'
        '<meta content="https://img/x.jpg" property="og:image" />';
    final og = ogMetaFrom(html);
    expect(og.title, 'Thriller');
    expect(og.image, 'https://img/x.jpg');
  });

  test('ogMetaFrom returns nulls when tags are missing', () {
    final og = ogMetaFrom('<html></html>');
    expect(og.title, isNull);
    expect(og.description, isNull);
    expect(og.image, isNull);
  });

  test('normalizeUrl only adds a scheme when there is none', () {
    expect(normalizeUrl('tidal.com/track/1'), 'https://tidal.com/track/1');
    expect(
      normalizeUrl('http://tidal.com/track/1'),
      'http://tidal.com/track/1',
    );
  });

  test('cleanLink finds the link in text', () {
    expect(
      cleanLink('Listen to this (https://tidal.com/track/1).'),
      'https://tidal.com/track/1',
    );
    expect(cleanLink('  tidal.com/track/1 '), 'tidal.com/track/1');
  });

  test('cleanLink drops si', () {
    expect(
      cleanLink('https://open.spotify.com/track/abc?si=123'),
      'https://open.spotify.com/track/abc',
    );
    expect(
      cleanLink('https://music.youtube.com/watch?v=abc&si=123&list=x'),
      'https://music.youtube.com/watch?v=abc&list=x',
    );
    expect(
      cleanLink('https://music.youtube.com/watch?v=abc'),
      'https://music.youtube.com/watch?v=abc',
    );
  });
}
