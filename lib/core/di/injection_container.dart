import '../../features/ocr_scanner/data/datasources/gemini_ocr_datasource.dart';
import '../../features/ocr_scanner/data/datasources/image_picker_datasource.dart';
import '../../features/ocr_scanner/data/repositories/ocr_repository_impl.dart';
import '../../features/ocr_scanner/domain/repositories/ocr_repository.dart';
import '../../features/ocr_scanner/domain/usecases/scan_image_usecase.dart';
import '../../features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';

class InjectionContainer {
  InjectionContainer._();

  static final ImagePickerDataSource _imagePickerDataSource =
      ImagePickerDataSource();

  static const GeminiOcrDataSource _geminiOcrDataSource = GeminiOcrDataSource();

  static final OcrRepository ocrRepository = OcrRepositoryImpl(
    imagePickerDataSource: _imagePickerDataSource,
    geminiOcrDataSource: _geminiOcrDataSource,
  );

  static final PickImageUseCase pickImageUseCase = PickImageUseCase(
    ocrRepository,
  );

  static final ExtractTextUseCase extractTextUseCase = ExtractTextUseCase(
    ocrRepository,
  );

  static OcrViewModel createOcrViewModel() {
    return OcrViewModel(
      pickImageUseCase: pickImageUseCase,
      extractTextUseCase: extractTextUseCase,
    );
  }
}
