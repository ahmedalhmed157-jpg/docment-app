import 'dart:math';

import 'package:image_picker/image_picker.dart';

import '../../../../core/platform/app_file.dart';
import '../../domain/entities/image_source_type.dart';

class ImagePickerDataSource {
  final ImagePicker _picker;

  ImagePickerDataSource({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  Future<AppFile?> pickImage(ImageSourceType source) async {
    final imageSource = switch (source) {
      ImageSourceType.camera => ImageSource.camera,
      ImageSourceType.gallery => ImageSource.gallery,
    };

    final XFile? pickedFile = await _picker.pickImage(
      source: imageSource,
      imageQuality: 85,
      maxWidth: 1800,
    );

    if (pickedFile == null) return null;
    final bytes = await pickedFile.readAsBytes();
    final name = pickedFile.name.isNotEmpty
        ? pickedFile.name
        : 'picked-image.jpg';
    final path = pickedFile.path.isNotEmpty
        ? pickedFile.path
        : 'webpicked://${DateTime.now().microsecondsSinceEpoch}'
              '_${Random.secure().nextInt(1 << 30).toRadixString(36)}.jpg';

    return makeAppFile(path: path, name: name, bytes: bytes);
  }
}
