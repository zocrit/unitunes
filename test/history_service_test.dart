import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unitunes/models/history_entry.dart';
import 'package:unitunes/services/history_service.dart';

HistoryEntry entry(int n, {String title = 'Song'}) => HistoryEntry(
  title: title,
  sourceUrl: 'https://a/$n',
  targetUrl: 'https://b/$n',
  sourceId: 'a',
  targetId: 'b',
  timestamp: DateTime(2026),
);

void main() {
  Future<HistoryService> open() async =>
      HistoryService(await SharedPreferences.getInstance());

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('newest first after reopening', () async {
    final history = await open();
    await history.add(entry(1));
    await history.add(entry(2));
    expect(
      [for (final e in (await open()).entries) e.sourceUrl],
      ['https://a/2', 'https://a/1'],
    );
  });

  test('replaces the same link', () async {
    final history = await open();
    await history.add(entry(1, title: 'Old'));
    await history.add(entry(1, title: 'New'));
    expect(history.entries.single.title, 'New');
  });

  test('keeps 100 entries', () async {
    final history = await open();
    for (var i = 0; i < 105; i++) {
      await history.add(entry(i));
    }
    expect(history.entries, hasLength(100));
    expect(history.entries.first.sourceUrl, 'https://a/104');
  });

  test('remove and clear', () async {
    final history = await open();
    await history.add(entry(1));
    await history.add(entry(2));
    await history.remove(history.entries.first);
    expect((await open()).entries.single.sourceUrl, 'https://a/1');
    await history.clear();
    expect((await open()).entries, isEmpty);
  });

  test('reload', () async {
    final history = await open();
    expect(history.entries, isEmpty);
    await (await open()).add(entry(1));
    await history.reload();
    expect(history.entries, hasLength(1));
  });

  test('remove after reload', () async {
    final history = await open();
    await history.add(entry(1));
    final shown = history.entries.single;
    await history.reload();
    await history.remove(shown);
    expect(history.entries, isEmpty);
  });

  test('add keeps entries from other instances', () async {
    final home = await open();
    final share = await open();
    expect(home.entries, isEmpty);
    await share.add(entry(1));
    await home.add(entry(2));
    expect((await open()).entries, hasLength(2));
  });

  test('ignores broken data', () async {
    SharedPreferences.setMockInitialValues({'conversion_history': 'nope'});
    expect((await open()).entries, isEmpty);
    SharedPreferences.setMockInitialValues({
      'conversion_history': '[{"title": "half an entry"}, 3]',
    });
    expect((await open()).entries, isEmpty);
  });
}
