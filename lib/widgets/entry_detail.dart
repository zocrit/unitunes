import 'package:flutter/material.dart';
import '../models/history_entry.dart';
import '../services/music_service.dart';
import '../utils.dart';

class ConversionDetailContent extends StatelessWidget {
  static final _artRadius = BorderRadius.circular(16);

  final HistoryEntry entry;
  final List<MusicService> services;

  const ConversionDetailContent({
    super.key,
    required this.entry,
    required this.services,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final sourceName = services.displayNameFor(entry.sourceId);
    final targetName = services.displayNameFor(entry.targetId);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (entry.imageUrl != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: _artRadius,
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: 0.15),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: _artRadius,
                    child: Image.network(
                      entry.imageUrl!,
                      width: 200,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder:
                          (_, _, _) => const SizedBox(
                            width: 200,
                            height: 200,
                            child: Center(
                              child: Icon(Icons.music_note, size: 48),
                            ),
                          ),
                    ),
                  ),
                ),
              ),
            Text(
              entry.displayTitle,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            _linkRow(context, 'From $sourceName', entry.sourceUrl, colorScheme, textTheme),
            const SizedBox(height: 8),
            _linkRow(context, 'To $targetName', entry.targetUrl, colorScheme, textTheme),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => openLink(entry.targetUrl),
              icon: const Icon(Icons.open_in_new),
              label: Text('Open in $targetName'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _linkRow(
    BuildContext context,
    String label,
    String url,
    ColorScheme colorScheme,
    TextTheme textTheme,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.tertiary,
                ),
              ),
            ),
            IconButton(
              onPressed: () => copyAndNotify(context, url),
              icon: const Icon(Icons.copy, size: 18),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ],
    );
  }
}

class EntryDetailPage extends StatelessWidget {
  final HistoryEntry entry;
  final List<MusicService> services;

  const EntryDetailPage({
    super.key,
    required this.entry,
    required this.services,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Details')),
      body: ConversionDetailContent(entry: entry, services: services),
    );
  }
}
