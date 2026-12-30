import 'dart:async';
import 'dart:io';
import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:unitunes/conversion_controller.dart';
import 'package:unitunes/models/conversion_state.dart';
import 'package:unitunes/models/history_entry.dart';
import 'package:unitunes/models/search_models.dart';
import 'package:unitunes/services/history_service.dart';
import 'package:unitunes/services/music_service.dart';

class FakeService implements MusicService {
  @override
  final String id;
  @override
  bool canSearch = true;
  List<SearchResult> results = [
    SearchResult(url: 'https://b/1', title: 'Song', artist: 'Artist'),
  ];
  Completer<void>? wait;
  Object? error;
  int searches = 0;

  FakeService(this.id);

  @override
  String get displayName => id.toUpperCase();
  @override
  Color get brandColor => const Color(0xFF000000);
  @override
  bool detect(String text) => text.startsWith('https://$id/');
  @override
  Future<SearchParams?> parse(String text) async =>
      SearchParams(title: 'Song', artist: 'Artist', type: ContentType.song);
  @override
  Future<List<SearchResult>> search(SearchParams params) async {
    searches++;
    await wait?.future;
    if (error != null) throw error!;
    return results;
  }
}

void main() {
  late FakeService a, b;
  late HistoryService history;
  late ConversionController controller;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    a = FakeService('a');
    b = FakeService('b');
    history = HistoryService(await SharedPreferences.getInstance());
    controller = ConversionController(services: [a, b], history: history);
  });

  Future<String> errorFor(String link, {String targetId = 'b'}) async =>
      (await controller.convert(link, targetId: targetId) as ConversionError)
          .message;

  test('saves to history and uses it as cache', () async {
    final result = await controller.convert('https://a/1', targetId: 'b');
    expect((result as Converted).entry.targetUrl, 'https://b/1');
    expect(controller.state, same(result));
    expect(history.entries.single.verified, isTrue);

    await controller.convert('https://a/1', targetId: 'b');
    expect(b.searches, 1);
  });

  test('ignores unverified entries in history', () async {
    await history.add(
      HistoryEntry(
        title: 'Wrong',
        sourceUrl: 'https://a/1',
        targetUrl: 'https://b/wrong',
        sourceId: 'a',
        targetId: 'b',
        timestamp: DateTime(2026),
      ),
    );
    await controller.convert('https://a/1', targetId: 'b');
    expect(history.entries.single.targetUrl, 'https://b/1');
  });

  test('error messages', () async {
    expect(await errorFor('https://c/1'), 'Unsupported link');
    expect(await errorFor('https://b/1'), 'This link is already from B');

    b.results = [SearchResult(url: 'x', title: 'Song', artist: 'Someone')];
    expect(await errorFor('https://a/1'), 'No match found on B');

    b.canSearch = false;
    expect(await errorFor('https://a/1'), 'Missing B API key');
    expect(history.entries, isEmpty);
  });

  test('network errors can be retried', () async {
    Future<ConversionError> fail(Object error) async {
      b.error = error;
      return await controller.convert('https://a/1', targetId: 'b')
          as ConversionError;
    }

    const offline = 'Check your connection';
    final socket = await fail(const SocketException('offline'));
    expect(socket.message, offline);
    expect(socket.canRetry, isTrue);
    expect((await fail(TimeoutException('slow'))).message, offline);
    expect((await fail(StateError('bug'))).message, 'Conversion failed');

    final unsupported = await controller.convert('nope', targetId: 'b');
    expect((unsupported as ConversionError).canRetry, isFalse);
  });

  test('reset cancels the conversion', () async {
    b.wait = Completer();
    final pending = controller.convert('https://a/1', targetId: 'b');
    await pumpEventQueue();
    controller.reset();
    b.wait!.complete();
    expect(await pending, isNull);
    expect(controller.state, isA<Idle>());
    expect(history.entries, isEmpty);
  });

  test('new link replaces the running one', () async {
    b.wait = Completer();
    final first = controller.convert('https://a/1', targetId: 'b');
    await pumpEventQueue();
    expect(await controller.convert('https://a/1', targetId: 'b'), isNull);

    final second = controller.convert('https://a/2', targetId: 'b');
    b.wait!.complete();
    expect(await first, isNull);
    expect((await second as Converted).entry.sourceUrl, 'https://a/2');
  });
}
