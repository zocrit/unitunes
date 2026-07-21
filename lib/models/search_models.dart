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
  final String? name;
  final String? album;
  final String? artist;
  final String? imageUrl;
  final ContentType type;

  SearchParams({
    this.name,
    this.album,
    this.artist,
    this.imageUrl,
    required this.type,
  });

  String get query {
    final parts = switch (type) {
      ContentType.album => [album, artist],
      ContentType.artist => [artist],
      ContentType.song => [name, artist],
    };
    return parts.whereType<String>().where((s) => s.isNotEmpty).join(' ');
  }
}

class SearchResult {
  final String url;
  final String title;

  SearchResult({required this.url, required this.title});
}
