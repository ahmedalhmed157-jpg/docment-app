import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/localization/app_strings.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/features/finance/presentation/pages/document_summaries_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/duplicates_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/image_comparison_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/price_insights_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/receipt_ledger_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/reminders_page.dart';
import 'package:ocr_app/features/finance/presentation/pages/smart_search_page.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;
}

class _FailingPathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async {
    throw StateError('storage unavailable');
  }
}

Widget _app(Widget child) {
  return MaterialApp(
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.darkTheme,
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr_app_smart_pages_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  testWidgets('smart feature pages render empty states on a compact phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final pages = <({Widget page, String title})>[
      (page: const ReceiptLedgerPage(), title: AppStrings(true).ledgerTitle),
      (page: const SmartSearchPage(), title: AppStrings(true).quickSearch),
      (
        page: const PriceInsightsPage(),
        title: AppStrings(true).priceChangesTitle,
      ),
      (page: const RemindersPage(), title: AppStrings(true).reminderTitle),
      (
        page: const DocumentSummariesPage(),
        title: AppStrings(true).documentSummariesTitle,
      ),
      (
        page: const DuplicatesPage(),
        title: AppStrings(true).duplicateCheckTitle,
      ),
      (
        page: const ImageComparisonPage(),
        title: AppStrings(true).compareImages,
      ),
    ];

    for (final entry in pages) {
      await tester.pumpWidget(_app(entry.page));
      await tester.pumpAndSettle();
      expect(
        find.text(entry.title),
        findsWidgets,
        reason: 'Missing ${entry.title}',
      );
      expect(
        tester.takeException(),
        isNull,
        reason: '${entry.title} overflowed or threw',
      );
    }
  });

  testWidgets('smart search filters results as the user types', (tester) async {
    await tester.pumpWidget(_app(const SmartSearchPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'حليب');
    await tester.pumpAndSettle();

    expect(find.text('0 نتيجة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a failed history read shows a retry instead of a loading loop', (
    tester,
  ) async {
    PathProviderPlatform.instance = _FailingPathProvider();

    for (final page in const <Widget>[
      ReceiptLedgerPage(),
      SmartSearchPage(),
      PriceInsightsPage(),
    ]) {
      await tester.pumpWidget(_app(page));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings(true).loadFailed), findsWidgets);
      expect(find.byTooltip(AppStrings(true).retry), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });
}
