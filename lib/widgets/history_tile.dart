import 'package:flutter/material.dart';
import '../models/history_entry.dart';
import '../services/history_service.dart';
import '../services/music_service.dart';
import 'entry_actions.dart';

class HistoryTile extends StatelessWidget {
  final HistoryEntry entry;
  final List<MusicService> services;
  final HistoryService history;
  final EdgeInsetsGeometry? contentPadding;

  const HistoryTile({
    super.key,
    required this.entry,
    required this.services,
    required this.history,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = entry.imageUrl;
    return ListTile(
      onTap: () => showBrowseActionSheet(context, entry, services, history),
      contentPadding: contentPadding,
      leading: SizedBox(
        width: 40,
        height: 40,
        child: imageUrl == null
            ? const Icon(Icons.music_note)
            : ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Icon(Icons.music_note),
                ),
              ),
      ),
      title: Text(
        entry.displayTitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${services.displayNameFor(entry.targetId)} · ${entry.relativeTime}',
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
