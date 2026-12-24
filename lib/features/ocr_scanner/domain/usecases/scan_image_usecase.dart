import '../../../../core/platform/app_file.dart';
import '../entities/image_source_type.dart';
import '../entities/ocr_result.dart';
import '../repositories/ocr_repository.dart';

class PickImageUseCase {
  final OcrRepository _repository;

  const PickImageUseCase(this._repository);

  Future<AppFile?> call(ImageSourceType source) {
    return _repository.pickImage(source);
  }
}

class ExtractTextUseCase {
  final OcrRepository _repository;

  const ExtractTextUseCase(this._repository);

  Future<OcrResult> call(AppFile imageFile) {
    return _repository.extractTextFromImage(imageFile);
  }
}
