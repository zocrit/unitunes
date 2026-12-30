import 'package:diacritic/diacritic.dart';
import '../models/search_models.dart';

SearchResult? bestMatch(SearchParams wanted, List<SearchResult> results) {
  SearchResult? best;
  var bestScore = 0;
  for (final result in results) {
    final score = _score(wanted, result);
    if (score > bestScore) {
      best = result;
      bestScore = score;
    }
  }
  return best;
}

final _dash = RegExp(r'\s[-–]\s');

int _score(SearchParams wanted, SearchResult found) {
  if (_sameArtist(wanted.artist, found.artist)) {
    final score = _titleScore(wanted.title, found.title);
    if (score > 0) return score;
  }

  // "Artist - Song (Official Video)"
  final dash = _dash.firstMatch(wanted.title);
  if (dash == null || found.artist == null) return 0;
  return _sameArtist(wanted.title.substring(0, dash.start), found.artist)
      ? _titleScore(wanted.title.substring(dash.end), found.title)
      : 0;
}

int _titleScore(String wanted, String found) {
  final a = _simplify(wanted);
  final b = _simplify(found);
  if (a == b) return 4;
  if (_otherRecording.hasMatch(a) != _otherRecording.hasMatch(b)) return 0;

  final shortA = _withoutVersion(wanted);
  final shortB = _withoutVersion(found);
  if (_simplify(shortA) == _simplify(shortB)) return 3;

  if (shortA.contains(_brackets) != shortB.contains(_brackets) &&
      _simplify(_withoutBrackets(shortA)) ==
          _simplify(_withoutBrackets(shortB))) {
    return 2;
  }
  return _differentScripts(a, b) ? 1 : 0;
}

bool _sameArtist(String? wanted, String? found) {
  if (wanted == null || found == null) return true;
  final a = _simplify(wanted);
  final b = _simplify(found);
  if (a == b || _differentScripts(a, b)) return true;
  final wantedWords = _artistWords(a);
  final foundWords = _artistWords(b);
  if (wantedWords.isEmpty || foundWords.isEmpty) return false;
  return wantedWords.containsAll(foundWords) ||
      foundWords.containsAll(wantedWords);
}

Set<String> _artistWords(String name) =>
    name.split(' ').toSet()..removeAll(const {'', 'and', 'the'});

final _otherRecording = RegExp(
  r'\b(karaoke|instrumental|tribute|cover|remix)\b',
);

final _version = RegExp(
  r'\b(feat|ft|with|from|official|video|audio|lyrics?|visuali[sz]er|'
  r'remaster(ed)?|live|version|edit|mix|mono|stereo|deluxe|edition|explicit|'
  r'single|ep|anniversary|bonus|acoustic|demo)\b',
  caseSensitive: false,
);
final _brackets = RegExp(r'\([^)]*\)|\[[^\]]*\]');
final _featuring = RegExp(r'\s(feat|ft)\.?\s.*$', caseSensitive: false);

String _withoutVersion(String title) {
  final parts = title
      .replaceAllMapped(
        _brackets,
        (m) => _version.hasMatch(m[0]!) ? ' ' : m[0]!,
      )
      .replaceFirst(_featuring, '')
      .split(_dash);
  while (parts.length > 1 && _version.hasMatch(parts.last)) {
    parts.removeLast();
  }
  final short = parts.join(' - ');
  return short.trim().isEmpty ? title : short;
}

String _withoutBrackets(String title) {
  final short = title.replaceAll(_brackets, ' ');
  return short.trim().isEmpty ? title : short;
}

final _combiningAccents = RegExp('[\u0300-\u036f]');
final _apostrophes = RegExp("['’‘`]");
final _nonWord = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

final _exclamationI = RegExp(r'(?<=[a-z])!(?=[a-z])');
final _dollarS = RegExp(r'\$(?=[a-z])|(?<=[a-z])\$');

String _simplify(String text) => removeDiacritics(text)
    .toLowerCase()
    .replaceAll(_combiningAccents, '')
    .replaceAll(_exclamationI, 'i')
    .replaceAll(_dollarS, 's')
    .replaceAll(_apostrophes, '')
    .replaceAll(_nonWord, ' ')
    .trim();

final _nonLatin = RegExp(r'(?!\p{Script=Latin})\p{L}', unicode: true);

// "米津玄師" vs "Kenshi Yonezu"
bool _differentScripts(String a, String b) =>
    _nonLatin.hasMatch(a) != _nonLatin.hasMatch(b);
