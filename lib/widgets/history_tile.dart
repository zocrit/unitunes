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
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 40,
                child:
                    entry.imageUrl != null
                        ? ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: Image.network(
                            entry.imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, _, _) =>
                                    const Center(child: Icon(Icons.music_note)),
                          ),
                        )
                        : const Center(child: Icon(Icons.music_note)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        entry.displayTitle,
                        maxLines: 1,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '$targetName · ${entry.relativeTime}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
              const Center(child: Icon(Icons.chevron_right)),
            ],
          ),
        ),
      ),
    );
  }
}
