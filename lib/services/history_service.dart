import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/history_entry.dart';

class HistoryService extends ChangeNotifier {
  static const _key = 'conversion_history';
  static const _maxEntries = 100;

  final SharedPreferences _prefs;

  late List<HistoryEntry> _entries = _load();

  HistoryService(this._prefs);

  List<HistoryEntry> get entries => _entries;

  List<HistoryEntry> _load() {
    final raw = _prefs.getString(_key);
    if (raw == null) return [];
    final List list;
    try {
      list = jsonDecode(raw) as List;
    } catch (e) {
      debugPrint('history blob unreadable, starting fresh: $e');
      return [];
    }
    return [
      for (final item in list)
        if (item is Map<String, dynamic>) ?_tryParse(item),
    ];
  }

  static HistoryEntry? _tryParse(Map<String, dynamic> json) {
    try {
      return HistoryEntry.fromJson(json);
    } catch (e) {
      debugPrint('history entry parse failed: $e');
      return null;
    }
  }

  // ShareActivity writes to the same prefs
  Future<void> reload() async {
    await _prefs.reload();
    _entries = _load();
    notifyListeners();
  }

  HistoryEntry? find(String sourceUrl, String targetId) =>
      _entries.where((e) => e.isFor(sourceUrl, targetId)).firstOrNull;

  Future<void> add(HistoryEntry entry) async {
    await reload();
    await _save([entry, ..._without(entry)].take(_maxEntries).toList());
  }

  Future<void> remove(HistoryEntry entry) async {
    await reload();
    await _save(_without(entry));
  }

  Future<void> clear() => _save([]);

  List<HistoryEntry> _without(HistoryEntry entry) => [
    for (final e in _entries)
      if (!e.isFor(entry.sourceUrl, entry.targetId)) e,
  ];

  Future<void> _save(List<HistoryEntry> entries) async {
    _entries = entries;
    notifyListeners();
    await _prefs.setString(
      _key,
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }
}
