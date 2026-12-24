import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/localization/app_strings.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/image_source_type.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';
import 'package:ocr_app/features/ocr_scanner/domain/repositories/ocr_repository.dart';
import 'package:ocr_app/features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import 'package:ocr_app/features/scan/presentation/pages/scan_page.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakePathProvider extends PathProviderPlatform {
  @override
  Future<String?> getApplicationDocumentsPath() async =>
      Directory.systemTemp.path;

  @override
  Future<String?> getTemporaryPath() async => Directory.systemTemp.path;
}

class _FakeOcrRepository implements OcrRepository {
  @override
  Future<File?> pickImage(ImageSourceType source) async => null;

  @override
  Future<OcrResult> extractTextFromImage(File imageFile) async =>
      const OcrResult(text: '');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final strings = AppStrings(true);

  setUp(() {
    PathProviderPlatform.instance = _FakePathProvider();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'scanner, receipt, and OCR have separate buttons and source sheets',
    (tester) async {
      final viewModel = OcrViewModel(
        pickImageUseCase: PickImageUseCase(_FakeOcrRepository()),
        extractTextUseCase: ExtractTextUseCase(_FakeOcrRepository()),
      );
      addTearDown(viewModel.dispose);

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.darkTheme,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            body: ScanPage(viewModel: viewModel, onNavigate: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(FilledButton, strings.scanAction),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, strings.receiptScannerAction),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, strings.ocrSectionTitle),
        findsOneWidget,
      );

      // Scanner button opens only scanner sources.
      await tester.tap(find.widgetWithText(FilledButton, strings.scanAction));
      await tester.pumpAndSettle();
      expect(find.text(strings.scanSectionTitle), findsOneWidget);
      expect(find.text(strings.sourceScannerCamera), findsOneWidget);
      expect(find.text(strings.sourceScannerGallery), findsOneWidget);
      expect(find.text(strings.sourceOcrCamera), findsNothing);
      expect(find.text(strings.sourceReceiptCamera), findsNothing);

      await tester.tap(find.text(strings.sourceScannerCamera));
      await tester.pumpAndSettle();

      // Receipt scanner opens only receipt OCR sources.
      await tester.tap(
        find.widgetWithText(FilledButton, strings.receiptScannerAction),
      );
      await tester.pumpAndSettle();
      expect(find.text(strings.receiptScannerSectionTitle), findsOneWidget);
      expect(find.text(strings.sourceReceiptCamera), findsOneWidget);
      expect(find.text(strings.sourceReceiptGallery), findsOneWidget);
      expect(find.text(strings.sourceOcrCamera), findsNothing);
      expect(find.text(strings.sourceScannerCamera), findsNothing);

      await tester.tap(find.text(strings.sourceReceiptCamera));
      await tester.pumpAndSettle();

      // OCR button opens only text OCR sources.
      await tester.tap(
        find.widgetWithText(OutlinedButton, strings.ocrSectionTitle),
      );
      await tester.pumpAndSettle();
      expect(find.text(strings.ocrSectionTitle), findsNWidgets(2));
      expect(find.text(strings.sourceOcrCamera), findsOneWidget);
      expect(find.text(strings.sourceOcrGallery), findsOneWidget);
      expect(find.text(strings.sourceScannerCamera), findsNothing);
      expect(find.text(strings.sourceReceiptCamera), findsNothing);

      expect(tester.takeException(), isNull);
    },
  );
}
