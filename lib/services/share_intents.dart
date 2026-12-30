import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

typedef Share = ({String text, String? targetId});

const _channel = MethodChannel('io.github.zocrit.unitunes/share_target');

Future<Share?> initialShare() async {
  try {
    final items = await ReceiveSharingIntent.instance.getInitialMedia();
    if (items.isEmpty) return null;
    final share = await _toShare(items);
    ReceiveSharingIntent.instance.reset();
    return share;
  } catch (e) {
    debugPrint('initial share failed: $e');
    Fluttertoast.showToast(msg: "Couldn't read shared link");
    return null;
  }
}

Stream<Share> incomingShares() => ReceiveSharingIntent.instance
    .getMediaStream()
    .where((items) => items.isNotEmpty)
    .asyncMap(_toShare);

Future<Share> _toShare(List<SharedMediaFile> items) async => (
  text: await _textFrom(items),
  targetId: await _invoke('getShareTargetType'),
);

Future<String> _textFrom(List<SharedMediaFile> items) async {
  final candidates = [
    for (final item in items) item.path,
    for (final item in items) ?item.message,
  ];
  for (final text in candidates) {
    if (text.contains(RegExp('https?://'))) return text;
  }
  // Some apps (e.g. Tidal) put the URL in EXTRA_TEXT but the plugin
  // discards it when EXTRA_STREAM is also present. Read it directly.
  return await _invoke('getShareText') ?? items.first.path;
}

Future<String?> _invoke(String method) async {
  try {
    return await _channel.invokeMethod<String>(method);
  } catch (e) {
    debugPrint('$method failed: $e');
    return null;
  }
}
