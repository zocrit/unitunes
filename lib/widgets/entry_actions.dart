import 'package:flutter/material.dart';
import '../models/history_entry.dart';
import '../services/history_service.dart';
import '../services/music_service.dart';
import '../utils.dart';
import 'entry_detail.dart';

void showBrowseActionSheet(
  BuildContext context,
  HistoryEntry entry,
  List<MusicService> services,
  HistoryService history,
) {
  showEntryActionSheet(
    context,
    title: entry.title,
    targetLabel: services.displayNameFor(entry.targetId),
    onCopy: () => copyLink(entry.targetUrl),
    onShare: () => shareLink(entry.targetUrl),
    onOpen: () => openLink(entry.targetUrl),
    onShowDetails: () => Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EntryDetailPage(entry: entry, services: services),
      ),
    ),
    onRemove: () => history.remove(entry),
  );
}

void showEntryActionSheet(
  BuildContext context, {
  required String title,
  required String targetLabel,
  required VoidCallback onCopy,
  required VoidCallback onShare,
  required VoidCallback onOpen,
  required VoidCallback onShowDetails,
  VoidCallback? onRemove,
}) {
  final actions = [
    (Icons.copy, 'Copy link', onCopy),
    (Icons.share, 'Share link', onShare),
    (Icons.open_in_new, 'Open in $targetLabel', onOpen),
    (Icons.info_outline, 'Show details', onShowDetails),
    if (onRemove != null)
      (Icons.delete_outline, 'Remove from history', onRemove),
  ];

  showModalBottomSheet(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ),
          for (final (icon, label, action) in actions)
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () {
                Navigator.pop(ctx);
                action();
              },
            ),
        ],
      ),
    ),
  );
}
