import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/widgets/conversion_overlay.dart';
import 'package:unitunes/widgets/smile_painter.dart';

void main() {
  Widget overlay({required bool converted, double textScale = 1}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: ConversionOverlay(
            sourceColor: Colors.green,
            targetColor: Colors.red,
            converted: converted,
          ),
        ),
      );

  testWidgets('has semantics labels', (tester) async {
    await tester.pumpWidget(overlay(converted: false));
    expect(find.bySemanticsLabel('Converting...'), findsOneWidget);
    await tester.pumpWidget(overlay(converted: true));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Converted!'), findsOneWidget);
  });

  testWidgets('scales text up to 2x', (tester) async {
    for (final (scale, fontSize) in [(1.0, 14.0), (1.5, 21.0), (3.0, 28.0)]) {
      await tester.pumpWidget(overlay(converted: true, textScale: scale));
      await tester.pumpAndSettle();
      final paint = tester.widget<CustomPaint>(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is SmilePainter,
        ),
      );
      expect((paint.painter! as SmilePainter).fontSize, fontSize);
    }
  });
}
