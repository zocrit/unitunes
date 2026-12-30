import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitunes/models/conversion_state.dart';
import 'package:unitunes/widgets/conversion_error_view.dart';

void main() {
  testWidgets('back and retry buttons', (tester) async {
    final taps = <String>[];
    Widget view({required bool canRetry}) => MaterialApp(
      home: ConversionErrorView(
        error: ConversionError(message: 'Oops', canRetry: canRetry),
        onBack: () => taps.add('back'),
        onRetry: () => taps.add('retry'),
      ),
    );

    await tester.pumpWidget(view(canRetry: false));
    expect(find.text('Try again'), findsNothing);
    await tester.tap(find.text('Back'));

    await tester.pumpWidget(view(canRetry: true));
    await tester.tap(find.text('Try again'));
    expect(taps, ['back', 'retry']);
  });
}
