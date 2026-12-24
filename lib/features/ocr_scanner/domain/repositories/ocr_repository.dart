import '../../../../core/platform/app_file.dart';
import '../entities/image_source_type.dart';
import '../entities/ocr_result.dart';

abstract class OcrRepository {
  Future<AppFile?> pickImage(ImageSourceType source);

  Future<OcrResult> extractTextFromImage(AppFile imageFile);
}
