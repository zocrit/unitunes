import 'package:flutter/material.dart';
import '../models/history_entry.dart';

class HistoryTile extends StatelessWidget {
  final HistoryEntry entry;
  final String targetName;
  final VoidCallback onTap;

  const HistoryTile({
    super.key,
    required this.entry,
    required this.targetName,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imageUrl = entry.imageUrl;
    return ListTile(
      onTap: onTap,
      leading: SizedBox(
        width: 40,
        height: 40,
        child:
            imageUrl == null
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
      subtitle: Text('$targetName · ${entry.relativeTime}'),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
