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
  testWidgets('First launch asks for the user name before the shell', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final settings = AppSettingsController();
    await settings.load();
    expect(settings.hasUserName, isFalse);

    final repository = _FakeOcrRepository();
    final viewModel = OcrViewModel(
      pickImageUseCase: PickImageUseCase(repository),
      extractTextUseCase: ExtractTextUseCase(repository),
    );

    await tester.pumpWidget(MyApp(viewModel: viewModel, settings: settings));
    expect(find.text('DocumentApp'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('أهلاً بك! ما اسمك؟'), findsOneWidget);
    expect(find.text('الماسح'), findsNothing);

    await tester.tap(find.text('متابعة'));
    await tester.pump();
    expect(find.text('اكتب اسمك للمتابعة'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'سارة');
    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();

    expect(settings.userName, 'سارة');
    expect(find.text('الماسح'), findsWidgets);

    final reloaded = AppSettingsController();
    await reloaded.load();
    expect(reloaded.userName, 'سارة');
  });
}
