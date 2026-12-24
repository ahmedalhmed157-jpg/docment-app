import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/settings/app_settings_controller.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/image_source_type.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';
import 'package:ocr_app/features/ocr_scanner/domain/repositories/ocr_repository.dart';
import 'package:ocr_app/features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import 'package:ocr_app/features/shell/presentation/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOcrRepository implements OcrRepository {
  @override
  Future<File?> pickImage(ImageSourceType source) async => null;

  @override
  Future<OcrResult> extractTextFromImage(File imageFile) async =>
      const OcrResult(text: '');
}

OcrViewModel _fakeViewModel() {
  final repo = _FakeOcrRepository();
  return OcrViewModel(
    pickImageUseCase: PickImageUseCase(repo),
    extractTextUseCase: ExtractTextUseCase(repo),
  );
}

void main() {
  testWidgets('Every main tab renders on a compact phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.user_name': 'أحمد',
    });
    final settings = AppSettingsController();
    await settings.load();
    final viewModel = _fakeViewModel();
    addTearDown(viewModel.dispose);

    await tester.pumpWidget(
      AppSettingsScope(
        controller: settings,
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.darkTheme,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: MainShell(viewModel: viewModel),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      find.byType(BackdropFilter),
      findsOneWidget,
      reason: 'Only the bottom navigation bar keeps the frosted-glass blur.',
    );

    for (final label in ['المكتبة', 'الماسح', 'السجل', 'الحساب']) {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'The $label tab should not overflow on a compact phone.',
      );
    }
  });
}
