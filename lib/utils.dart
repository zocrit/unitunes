import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> openLink(String url) async {
  try {
    final opened = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (opened) return;
  } catch (e) {
    debugPrint('open link failed: $e');
  }
  Fluttertoast.showToast(msg: "Couldn't open link");
}

Future<void> shareLink(String url) async {
  try {
    await SharePlus.instance.share(ShareParams(uri: Uri.parse(url)));
  } catch (e) {
    debugPrint('share failed: $e');
    Fluttertoast.showToast(msg: "Couldn't share link");
  }
}

void copyAndNotify(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(const SnackBar(content: Text('Link copied to clipboard')));
}
