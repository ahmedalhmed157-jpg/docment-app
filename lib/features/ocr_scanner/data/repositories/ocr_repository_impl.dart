import 'package:flutter/services.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/platform/app_file.dart';
import '../../domain/entities/image_source_type.dart';
import '../../domain/entities/ocr_result.dart';
import '../../domain/repositories/ocr_repository.dart';
import '../datasources/gemini_ocr_datasource.dart';
import '../datasources/image_picker_datasource.dart';

class OcrRepositoryImpl implements OcrRepository {
  final ImagePickerDataSource imagePickerDataSource;
  final GeminiOcrDataSource geminiOcrDataSource;

  const OcrRepositoryImpl({
    required this.imagePickerDataSource,
    required this.geminiOcrDataSource,
  });

  @override
  Future<AppFile?> pickImage(ImageSourceType source) async {
    try {
      return await imagePickerDataSource.pickImage(source);
    } on PlatformException catch (e) {
      if (e.code.contains('access_denied') || e.code.contains('permission')) {
        throw const ImagePickingFailure(
          'Permission denied for the camera or photo library.',
        );
      }
      throw const ImagePickingFailure();
    } catch (_) {
      throw const ImagePickingFailure();
    }
  }

  @override
  Future<OcrResult> extractTextFromImage(AppFile imageFile) async {
    try {
      return await geminiOcrDataSource.extract(imageFile);
    } on Failure {
      rethrow;
    } catch (_) {
      throw const OcrProcessingFailure();
    }
  }
}
