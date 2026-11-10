import 'dart:math';
import 'package:flutter/material.dart';

class SmilePainter extends CustomPainter {
  final String text;
  final double curve;

  const SmilePainter({required this.text, required this.curve});

  @override
  void paint(Canvas canvas, Size size) {
    const style = TextStyle(color: Colors.white70, fontSize: 14);

    const spacing = 1.5;

    final painters = <TextPainter>[];
    for (var i = 0; i < text.length; i++) {
      final tp = TextPainter(
        text: TextSpan(text: text[i], style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      painters.add(tp);
    }

    // Center based on the text without trailing dots so the "C" in
    // "Converting..." and "Converted!" stays at the same x position.
    final anchorLen = text.endsWith('...') ? text.length - 3 : text.length;
    var anchorWidth = 0.0;
    for (var i = 0; i < anchorLen; i++) {
      anchorWidth += painters[i].width;
    }
    anchorWidth += spacing * (anchorLen - 1);

    final depth = 16.0 * curve;
    var x = (size.width - anchorWidth) / 2;

    for (var i = 0; i < text.length; i++) {
      final tp = painters[i];
      final charCenter = x + tp.width / 2;
      final t = (charCenter - size.width / 2) / (anchorWidth / 2);
      final y = (size.height - 14) / 2 - depth * t * t;
      final angle = atan(-4 * depth * t / anchorWidth);

      canvas.save();
      canvas.translate(charCenter, y);
      canvas.rotate(angle);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();

      x += tp.width + spacing;
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(SmilePainter old) =>
      old.text != text || old.curve != curve;
}
