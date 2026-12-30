class HistoryEntry {
  static const _monthAbbr = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final String title;
  final String sourceUrl;
  final String targetUrl;
  final String sourceId;
  final String targetId;
  final DateTime timestamp;
  final String? imageUrl;
  final String? artist;

  // false for entries from before 0.4.0
  final bool verified;

  HistoryEntry({
    required this.title,
    required this.sourceUrl,
    required this.targetUrl,
    required this.sourceId,
    required this.targetId,
    required this.timestamp,
    this.imageUrl,
    this.artist,
    this.verified = false,
  });

  Map<String, dynamic> toJson() => {
    'title': title,
    'sourceUrl': sourceUrl,
    'targetUrl': targetUrl,
    'sourceId': sourceId,
    'targetId': targetId,
    'timestamp': timestamp.toIso8601String(),
    if (imageUrl != null) 'imageUrl': imageUrl,
    if (artist != null) 'artist': artist,
    if (verified) 'verified': true,
  };

  bool isFor(String sourceUrl, String targetId) =>
      this.sourceUrl == sourceUrl && this.targetId == targetId;

  String get displayTitle => artist == null ? title : '$title - $artist';

  String get relativeTime {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${timestamp.day} ${_monthAbbr[timestamp.month - 1]} ${timestamp.year}';
  }

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
    title: json['title'] as String,
    sourceUrl: json['sourceUrl'] as String,
    targetUrl: json['targetUrl'] as String,
    sourceId: json['sourceId'] as String,
    targetId: json['targetId'] as String,
    timestamp: DateTime.parse(json['timestamp'] as String),
    imageUrl: json['imageUrl'] as String?,
    artist: json['artist'] as String?,
    verified: json['verified'] == true,
  );
}
