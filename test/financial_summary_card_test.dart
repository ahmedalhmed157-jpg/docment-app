import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/features/finance/financial_calculator.dart';
import 'package:ocr_app/features/finance/presentation/widgets/financial_summary_card.dart';

void main() {
  testWidgets('financial card shows the computed receipt total', (
    tester,
  ) async {
    final report = FinancialCalculator.analyze(
      'قلم 2 × 500\nدفتر 800\nضريبة 100\nخصم 50\nالإجمالي 1850 د.ع',
    );
    expect(report.hasValues, isTrue);
    expect(report.computedTotal, 1850);
    expect(report.matchesDeclaration, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: FinancialSummaryCard(report: report),
          ),
        ),
      ),
    );

    expect(find.text('الملخص المالي'), findsOneWidget);
    expect(find.textContaining('1850'), findsWidgets);
    expect(find.text('المبلغ المكتوب'), findsOneWidget);

    await tester.tap(find.text('تفاصيل الحساب'));
    await tester.pumpAndSettle();

    expect(find.text('البنود المكتشفة'), findsOneWidget);
    expect(find.textContaining('2 × 500'), findsWidgets);
  });
}
