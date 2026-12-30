import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'models/conversion_state.dart';
import 'models/history_entry.dart';
import 'services/history_service.dart';
import 'services/music_service.dart';
import 'services/result_matcher.dart';

class ConversionSession {
  final String link;
  final MusicService? source;
  final String targetId;
  final bool fromShare;
  bool cancelled = false;

  ConversionSession({
    required this.link,
    required this.source,
    required this.targetId,
    required this.fromShare,
  });
}

class ConversionController extends ChangeNotifier {
  final List<MusicService> services;
  final HistoryService history;

  ConversionState _state = const Idle();
  ConversionSession? _session;

  ConversionController({required this.services, required this.history});

  ConversionState get state => _state;
  ConversionSession? get session => _session;

  Future<ConversionState?> convert(
    String text, {
    required String targetId,
    bool fromShare = false,
  }) async {
    final link = cleanLink(text);
    if (_isRunning(link, targetId)) return null;

    cancel();
    final session = _session = ConversionSession(
      link: link,
      source: services.where((s) => s.detect(link)).firstOrNull,
      targetId: targetId,
      fromShare: fromShare,
    );
    _setState(const Converting());

    final result = await _run(session);
    if (result == null || session.cancelled) return null;
    _setState(result);
    return result;
  }

  void cancel() => _session?.cancelled = true;

  void reset() {
    cancel();
    _session = null;
    _setState(const Idle());
  }

  bool _isRunning(String link, String targetId) {
    final current = _session;
    return _state is Converting &&
        current != null &&
        !current.cancelled &&
        current.link == link &&
        current.targetId == targetId;
  }

  Future<ConversionState?> _run(ConversionSession session) async {
    final source = session.source;
    if (source == null) {
      return const ConversionError(message: 'Unsupported link');
    }

    final target = services.byId(session.targetId);
    if (target == null) {
      return const ConversionError(message: 'Unknown target service');
    }

    if (source.id == target.id) {
      return ConversionError(
        message: 'This link is already from ${source.displayName}',
      );
    }

    final cached = history.find(session.link, target.id);
    if (cached != null && cached.verified) return Converted(entry: cached);

    if (!target.canSearch) {
      return ConversionError(message: "Missing ${target.displayName} API key");
    }

    String? imageUrl;
    try {
      final params = await source.parse(session.link);
      if (session.cancelled) return null;
      if (params == null) {
        return ConversionError(
          message: 'Could not parse ${source.displayName} link',
        );
      }

      imageUrl = params.imageUrl;
      _setState(Converting(imageUrl: imageUrl));

      final match = bestMatch(params, await target.search(params));
      if (session.cancelled) return null;
      if (match == null) {
        return ConversionError(
          message: 'No match found on ${target.displayName}',
          imageUrl: imageUrl,
        );
      }

      final entry = HistoryEntry(
        title: match.title,
        artist: match.artist,
        sourceUrl: session.link,
        targetUrl: match.url,
        sourceId: source.id,
        targetId: target.id,
        timestamp: DateTime.now(),
        imageUrl: imageUrl,
        verified: true,
      );
      await history.add(entry);
      return Converted(entry: entry);
    } catch (e) {
      debugPrint('conversion failed: $e');
      return ConversionError(
        message: e is SocketException || e is TimeoutException
            ? "Check your connection"
            : 'Conversion failed',
        imageUrl: imageUrl,
        canRetry: true,
      );
    }
  }

  void _setState(ConversionState value) {
    _state = value;
    notifyListeners();
  }

  @override
  void dispose() {
    cancel();
    super.dispose();
  }
}
