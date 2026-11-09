import 'package:flutter/material.dart';
import 'models/history_entry.dart';
import 'services/history_service.dart';
import 'services/music_service.dart';
import 'widgets/entry_actions.dart';
import 'widgets/history_tile.dart';

class HistoryPage extends StatefulWidget {
  final HistoryService historyService;
  final List<MusicService> services;

  const HistoryPage({
    super.key,
    required this.historyService,
    required this.services,
  });

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  late List<HistoryEntry> _entries;

  @override
  void initState() {
    super.initState();
    _entries = widget.historyService.load();
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Clear history'),
            content: const Text(
              'Are you sure you want to clear your conversion history?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Clear'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    await widget.historyService.clear();
    if (mounted) setState(() => _entries = []);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('History'),
        actions: [
          if (_entries.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: _clearHistory,
            ),
        ],
      ),
      body:
          _entries.isEmpty
              ? Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Text(
                    'No conversions yet.\nConverted links will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
              : ListView.builder(
                itemCount: _entries.length,
                itemBuilder: (context, index) {
                  final entry = _entries[index];
                  return HistoryTile(
                    entry: entry,
                    targetName: widget.services.displayNameFor(entry.targetId),
                    onTap:
                        () => showBrowseActionSheet(
                          context, entry, widget.services,
                        ),
                  );
                },
              ),
    );
  }
}
