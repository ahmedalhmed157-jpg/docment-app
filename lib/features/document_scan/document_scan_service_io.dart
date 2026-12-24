import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';

import 'scan_input_source.dart';

class DocumentScanService {
  const DocumentScanService();

  Future<List<String>> scan(ScanInputSource source) async {
    if (Platform.isAndroid) {
      try {
        return await _scanWithMlKit(
          isGalleryImport: source == ScanInputSource.gallery,
        );
      } on PlatformException catch (error) {
        // The user closed the scanner: not an error, just nothing picked.
        if (error.message == 'Operation cancelled') return const <String>[];
        // The scanner could not start, e.g. on phones without Google Play
        // services (some Huawei models): fall back to the plain picker below.
        if (error.message != 'Failed to start document scanner') rethrow;
      }
    }
    return _pickWithImagePicker(source);
  }

  Future<List<String>> _scanWithMlKit({required bool isGalleryImport}) async {
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const <DocumentFormat>{DocumentFormat.jpeg},
        mode: ScannerMode.full,
        pageLimit: 20,
        isGalleryImport: isGalleryImport,
      ),
    );

    try {
      final result = await scanner.scanDocument();
      return (result.images ?? const <String>[])
          .where((path) => path.isNotEmpty)
          .toList(growable: false);
    } finally {
      await scanner.close();
    }
  }

  Future<List<String>> _pickWithImagePicker(ScanInputSource source) async {
    final picker = ImagePicker();

    if (source == ScanInputSource.camera) {
      final image = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
        maxWidth: 3000,
      );
      if (image == null || image.path.isEmpty) return const <String>[];
      return <String>[image.path];
    }

    final images = await picker.pickMultiImage(
      imageQuality: 95,
      maxWidth: 3000,
    );
    return images
        .map((image) => image.path)
        .where((path) => path.isNotEmpty)
        .toList(growable: false);
  }
}
