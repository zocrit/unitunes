enum ContentType {
  song('track'),
  artist('artist'),
  album('album');

  final String urlSegment;
  const ContentType(this.urlSegment);

  static ContentType fromSegment(String segment) =>
      values.firstWhere((t) => t.urlSegment == segment);
}

class SearchParams {
  final String title;
  final String? artist;
  final String? imageUrl;
  final ContentType type;

  SearchParams({
    required this.title,
    this.artist,
    this.imageUrl,
    required this.type,
  });

  String get query =>
      [title, artist].whereType<String>().where((s) => s.isNotEmpty).join(' ');
}

class SearchResult {
  final String url;
  final String title;
  final String? artist;

  SearchResult({required this.url, required this.title, this.artist});
}
