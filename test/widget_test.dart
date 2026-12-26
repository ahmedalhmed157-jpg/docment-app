import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/error/failures.dart';
import 'package:ocr_app/core/localization/app_strings.dart';
import 'package:ocr_app/core/settings/app_settings_controller.dart';
import 'package:ocr_app/features/document_history/services/document_lock_service.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/image_source_type.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';
import 'package:ocr_app/features/ocr_scanner/domain/repositories/ocr_repository.dart';
import 'package:ocr_app/features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_state.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/widgets/extracted_text_card.dart';
import 'package:ocr_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOcrRepository implements OcrRepository {
  final bool shouldThrowError;

  _FakeOcrRepository({this.shouldThrowError = false});

  @override
  Future<File?> pickImage(ImageSourceType source) async {
    return File('test_receipt.jpg');
  }

  @override
  Future<OcrResult> extractTextFromImage(File imageFile) async {
    if (shouldThrowError) {
      throw const OcrProcessingFailure();
    }
    return const OcrResult(text: 'فاتورة ضريبية\nTAX INVOICE 37.50 SAR');
  }
}

OcrViewModel _fakeViewModel({bool shouldThrowError = false}) {
  final repo = _FakeOcrRepository(shouldThrowError: shouldThrowError);
  return OcrViewModel(
    pickImageUseCase: PickImageUseCase(repo),
    extractTextUseCase: ExtractTextUseCase(repo),
  );
}

void main() {
  testWidgets('Splash shows the brand then opens the shell', (
    WidgetTester tester,
  ) async {
    final viewModel = _fakeViewModel();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.user_name': 'أحمد',
    });
    final settings = AppSettingsController();
    await settings.load();

    await tester.pumpWidget(MyApp(viewModel: viewModel, settings: settings));

    expect(find.text('DocumentApp'), findsOneWidget);
    expect(
      find.text('0%'),
      findsOneWidget,
      reason: 'The splash shows a loading line with progress.',
    );
    final screenCenter =
        tester.view.physicalSize.width / tester.view.devicePixelRatio / 2;
    expect(
      tester.getCenter(find.text('DocumentApp')).dx,
      closeTo(screenCenter, 1),
      reason: 'The splash brand should be horizontally centered in RTL too.',
    );

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('DocumentApp'), findsOneWidget);
    expect(find.text('OCR'), findsNothing);
    expect(
      find.text('0%'),
      findsNothing,
      reason: 'The splash loading line should advance over three seconds.',
    );

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();

    expect(find.text('الماسح'), findsWidgets);
    expect(find.text('المكتبة'), findsOneWidget);
    expect(find.text('السجل'), findsWidgets);
    expect(find.text('الحساب'), findsOneWidget);
    expect(find.text('الرئيسية'), findsNothing);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text &&
            const <String>[
              'DocumentApp',
              'SCAN',
            ].contains(widget.data ?? widget.textSpan?.toPlainText()),
      ),
      findsOneWidget,
      reason:
          'The scanner is the home page and carries the rotating brand word.',
    );
  });

  test(
    'OcrViewModel transitions from initial to success when scanning',
    () async {
      final viewModel = _fakeViewModel();

      expect(viewModel.state.status, OcrStatus.initial);

      await viewModel.pickAndScanImage(ImageSourceType.gallery);

      expect(viewModel.state.status, OcrStatus.success);
      expect(
        viewModel.state.extractedText,
        'فاتورة ضريبية\nTAX INVOICE 37.50 SAR',
      );
      expect(viewModel.state.hasImage, isTrue);

      viewModel.clearScreen();
      expect(viewModel.state.status, OcrStatus.initial);
      expect(viewModel.state.hasImage, isFalse);
      expect(viewModel.state.hasText, isFalse);
    },
  );

  test(
    'ExtractedTextCard detects RTL for Arabic lines and LTR for English lines',
    () {
      expect(
        ExtractedTextCard.detectLineDirection('فاتورة ضريبية - 150 ريال'),
        TextDirection.rtl,
      );
      expect(
        ExtractedTextCard.detectLineDirection('1. قهوة عربية 25.00 SAR'),
        TextDirection.rtl,
      );
      expect(
        ExtractedTextCard.detectLineDirection('TAX INVOICE - 150 SAR'),
        TextDirection.ltr,
      );
      expect(
        ExtractedTextCard.detectLineDirection('1. Arabic Coffee 25.00 SAR'),
        TextDirection.ltr,
      );
    },
  );

  test('OcrViewModel emits user-friendly error message on failure', () async {
    final viewModel = _fakeViewModel(shouldThrowError: true);

    await viewModel.pickAndScanImage(ImageSourceType.camera);

    expect(viewModel.state.status, OcrStatus.error);
    expect(viewModel.state.hasError, isTrue);
    expect(
      viewModel.state.errorMessage,
      'Could not read the text from this image. Make sure the photo is clear and well lit, then try again.',
    );
  });

  test('Document lock service hashes and verifies numeric codes', () {
    const service = DocumentLockService();
    final hash = service.generateHash('1234');

    expect(hash, isNotEmpty);
    expect(service.verify('1234', hash), isTrue);
    expect(service.verify('4321', hash), isFalse);
    expect(service.verify('1234', null), isTrue);
    expect(service.isValidCode('1234'), isTrue);
    expect(service.isValidCode('123'), isFalse);
    expect(service.isValidCode('12ab'), isFalse);
  });

  test('AppStrings switches between Arabic and English labels', () {
    const arabic = AppStrings(true);
    const english = AppStrings(false);

    expect(arabic.home, 'الرئيسية');
    expect(english.home, 'Home');
    expect(arabic.library, 'المكتبة');
    expect(english.library, 'Library');
    expect(arabic.scan, 'الماسح');
    expect(english.scan, 'Scan');
  });
}
