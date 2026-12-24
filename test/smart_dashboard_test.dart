import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/localization/app_strings.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/presentation/widgets/smart_dashboard_card.dart';
import 'package:ocr_app/features/finance/presentation/widgets/smart_review_card.dart';
import 'package:ocr_app/features/finance/receipt_ledger.dart';
import 'package:ocr_app/features/finance/smart_document_data.dart';

Widget _app(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.darkTheme,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

SavedOcrDocument _receipt(double total) {
  return SavedOcrDocument(
    id: 'doc-$total',
    title: 'وصل $total',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['حليب 2 × 1500'],
    receiptData: <String, dynamic>{
      'is_receipt': true,
      'currency': 'د.ع',
      'total': total,
      'items': [
        <String, dynamic>{
          'name': 'حليب',
          'quantity': 2,
          'unit_price': total / 2,
          'line_total': total,
        },
      ],
    },
    smartData: <String, dynamic>{'purchase_date': '2026-11-25'},
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
  );
}

void main() {
  testWidgets('dashboard shows identity, total, quick actions and reminders', (
    tester,
  ) async {
    var ledgerTapped = 0;
    final ledger = ReceiptLedger.fromDocuments([
      _receipt(2600),
      _receipt(3000),
    ]);

    await tester.pumpWidget(
      _app(
        SmartDashboardCard(
          ledger: ledger,
          reminderCount: 2,
          onScan: () {},
          onLedger: () => ledgerTapped++,
          onSearch: () {},
          onAnalytics: () {},
          onReminders: () {},
          onSummaries: () {},
          onDuplicates: () {},
          onCompare: () {},
        ),
      ),
    );

    expect(find.text('المستندات الذكية'), findsOneWidget);
    expect(find.text('إدارة مستنداتك بطريقة أذكى'), findsWidgets);
    expect(find.text('إجمالي المشتريات المسجلة'), findsOneWidget);
    expect(find.textContaining('5600'), findsOneWidget);
    for (final label in [
      'امسح مستندًا',
      'دفتر الوصولات',
      'البحث الذكي',
      'تحليل المشتريات',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'Missing $label');
    }
    expect(find.text('2 تذكير'), findsOneWidget);

    await tester.tap(find.text('دفتر الوصولات'));
    expect(ledgerTapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('review card marks uncertain fields without claiming accuracy', (
    tester,
  ) async {
    final data = SmartDocumentData(
      store: 'متجر النموذج',
      purchaseDate: DateTime(2026, 11, 25),
      summary: 'مشتريات بقيمة 3000 د.ع',
      uncertainFields: const ['total'],
    );

    await tester.pumpWidget(_app(SmartReviewCard(data: data)));

    expect(find.text('مراجعة مطلوبة'), findsOneWidget);
    expect(find.text('حقول غير مؤكدة'), findsOneWidget);
    expect(find.text('total'), findsOneWidget);
    expect(find.textContaining('متجر النموذج'), findsOneWidget);
    expect(find.textContaining('ليس نسبة دقة فعلية'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('scan action can be hidden on web while other actions remain', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        SmartDashboardCard(
          ledger: ReceiptLedger.fromDocuments(const <SavedOcrDocument>[]),
          reminderCount: 0,
          onScan: () {},
          showScanAction: false,
          onLedger: () {},
          onSearch: () {},
          onAnalytics: () {},
          onReminders: () {},
          onSummaries: () {},
          onDuplicates: () {},
          onCompare: () {},
        ),
      ),
    );

    expect(find.text('امسح مستندًا'), findsNothing);
    for (final label in [
      'دفتر الوصولات',
      'البحث الذكي',
      'تحليل المشتريات',
      'ملخصات المستندات',
      'فحص الوصولات المكررة',
      'مقارنة الصورة الأصلية بالمعالجة',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'Missing $label');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('all seven smart entries are reachable from the dashboard', (
    tester,
  ) async {
    final tapped = <String>[];

    await tester.pumpWidget(
      _app(
        SmartDashboardCard(
          ledger: ReceiptLedger.fromDocuments(const <SavedOcrDocument>[]),
          reminderCount: 0,
          onScan: () => tapped.add('scan'),
          onLedger: () => tapped.add('ledger'),
          onSearch: () => tapped.add('search'),
          onAnalytics: () => tapped.add('analytics'),
          onReminders: () => tapped.add('reminders'),
          onSummaries: () => tapped.add('summaries'),
          onDuplicates: () => tapped.add('duplicates'),
          onCompare: () => tapped.add('compare'),
        ),
      ),
    );

    for (final entry in [
      ('امسح مستندًا', 'scan'),
      ('دفتر الوصولات', 'ledger'),
      ('البحث الذكي', 'search'),
      ('تحليل المشتريات', 'analytics'),
      ('التذكيرات', 'reminders'),
      ('ملخصات المستندات', 'summaries'),
      ('فحص الوصولات المكررة', 'duplicates'),
      ('مقارنة الصورة الأصلية بالمعالجة', 'compare'),
    ]) {
      await tester.tap(find.text(entry.$1).first);
      expect(
        tapped,
        contains(entry.$2),
        reason: '${entry.$1} was not tappable',
      );
    }
    expect(tapped, hasLength(8));
    expect(tester.takeException(), isNull);
  });

  test('smart labels are localized in English too', () {
    final strings = AppStrings(false);
    expect(strings.smartDashboardTitle, 'Smart documents');
    expect(strings.quickAnalytics, 'Purchase insights');
    expect(strings.compareImages, 'Compare original and processed');
    expect(
      AppStrings(true).scanWebUnavailable,
      'ماسح المستندات متاح في التطبيق فقط. يمكنك استخدام استخراج النص OCR على الويب.',
    );
  });
}
