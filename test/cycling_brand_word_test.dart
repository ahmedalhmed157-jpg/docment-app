import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/widgets/cycling_brand_word.dart';

void main() {
  testWidgets('Brand word cycles DocumentApp, OCR and SCAN every two seconds', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: CyclingBrandWord())),
      ),
    );

    expect(find.text('DocumentApp'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('OCR'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('SCAN'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('DocumentApp'), findsOneWidget);
  });
}
