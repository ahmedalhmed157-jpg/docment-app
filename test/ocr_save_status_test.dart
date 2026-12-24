import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocr_app/features/document_history/data/document_history_service.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/image_source_type.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';
import 'package:ocr_app/features/ocr_scanner/domain/repositories/ocr_repository.dart';
import 'package:ocr_app/features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_state.dart';
import 'package:ocr_app/features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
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

class _FakeOcrRepository implements OcrRepository {
  _FakeOcrRepository(this.imagePath);

  final String imagePath;

  @override
  Future<File?> pickImage(ImageSourceType source) async => File(imagePath);

  @override
  Future<OcrResult> extractTextFromImage(File imageFile) async {
    return const OcrResult(text: 'فاتورة اختبار');
  }
}

OcrViewModel _viewModel(String imagePath) {
  final repository = _FakeOcrRepository(imagePath);
  return OcrViewModel(
    pickImageUseCase: PickImageUseCase(repository),
    extractTextUseCase: ExtractTextUseCase(repository),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr_app_save_status_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  test(
    'a failed write is explicit and recoverable without opening a result',
    () async {
      final imagePath = '${root.path}/missing.jpg';
      final viewModel = _viewModel(imagePath);

      await viewModel.pickAndScanImage(ImageSourceType.gallery);

      expect(viewModel.state.status, OcrStatus.success);
      expect(viewModel.state.saveStatus, OcrSaveStatus.failed);
      expect(viewModel.state.savedDocumentId, isNull);
      expect(viewModel.state.canUseResult, isFalse);
      expect(await const DocumentHistoryService().getDocuments(), isEmpty);

      await File(imagePath)
          .writeAsBytes(img.encodeJpg(img.Image(width: 2, height: 2)));
      final retried = await viewModel.retrySave();

      expect(retried, isTrue);
      expect(viewModel.state.saveStatus, OcrSaveStatus.saved);
      expect(viewModel.state.canUseResult, isTrue);
      expect(viewModel.state.savedDocumentId, isNotNull);
      expect(await const DocumentHistoryService().getDocuments(), hasLength(1));
    },
  );

  test('a saved result can be used but a duplicate cannot', () {
    const saved = OcrState(
      status: OcrStatus.success,
      savedDocumentId: 'doc',
      saveStatus: OcrSaveStatus.saved,
      extractedText: 'نص',
    );
    const duplicate = OcrState(
      status: OcrStatus.success,
      duplicateDocumentId: 'existing',
      saveStatus: OcrSaveStatus.duplicate,
      extractedText: 'نص',
    );

    expect(saved.canUseResult, isTrue);
    expect(duplicate.canUseResult, isFalse);
  });
}
