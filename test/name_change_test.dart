import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/settings/app_settings_controller.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/image_source_type.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';
import 'package:ocr_app/features/ocr_scanner/domain/repositories/ocr_repository.dart';
import 'package:ocr_app/features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import 'package:ocr_app/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOcrRepository implements OcrRepository {
  @override
  Future<File?> pickImage(ImageSourceType source) async => null;

  @override
  Future<OcrResult> extractTextFromImage(File imageFile) async =>
      const OcrResult(text: '');
}

void main() {
  testWidgets('Changing the user name does not throw', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.user_name': 'أحمد',
    });
    final settings = AppSettingsController();
    await settings.load();
    final viewModel = OcrViewModel(
      pickImageUseCase: PickImageUseCase(_FakeOcrRepository()),
      extractTextUseCase: ExtractTextUseCase(_FakeOcrRepository()),
    );

    await tester.pumpWidget(MyApp(viewModel: viewModel, settings: settings));
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    await tester.tap(find.text('الحساب'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('تعديل الاسم'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'أحمد علي');
    await tester.tap(find.text('حفظ').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('أحمد علي'), findsWidgets);

    await tester.tap(find.text('المكتبة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('التزم الصمت يا أحمد علي'), findsOneWidget);
  });
}
