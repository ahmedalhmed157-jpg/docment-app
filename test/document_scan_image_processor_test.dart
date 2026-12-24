import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocr_app/features/document_scan/document_scan_image_processor.dart';

void main() {
  Uint8List sampleImage() {
    final source = img.Image(width: 20, height: 10);
    img.fill(source, color: img.ColorRgb8(210, 120, 60));
    return img.encodePng(source);
  }

  test('crops using normalized coordinates', () {
    final cropped = processScannedImage(
      sourceBytes: sampleImage(),
      crop: const Rect.fromLTWH(0, 0, 0.5, 1),
    );
    final decoded = img.decodeImage(cropped)!;

    expect(decoded.width, 10);
    expect(decoded.height, 10);
  });

  test('enhance converts the page to grayscale', () {
    final bytes = processScannedImage(
      sourceBytes: sampleImage(),
      crop: const Rect.fromLTWH(0, 0, 1, 1),
      enhance: true,
    );
    final decoded = img.decodeImage(bytes)!;
    final pixel = decoded.getPixel(0, 0);

    expect(pixel.r, pixel.g);
    expect(pixel.g, pixel.b);
  });

  test('filters produce usable full-resolution pages', () {
    const filters = <DocumentImageFilter>[
      DocumentImageFilter.original,
      DocumentImageFilter.grayscale,
      DocumentImageFilter.blackWhite,
      DocumentImageFilter.highContrast,
      DocumentImageFilter.sharpen,
    ];

    for (final filter in filters) {
      final bytes = applyDocumentImageFilter(
        sourceBytes: sampleImage(),
        filter: filter,
      );
      final decoded = img.decodeImage(bytes)!;
      expect(decoded.width, 20);
      expect(decoded.height, 10);
    }
  });

  test('grayscale and black-and-white filters remove color', () {
    for (final filter in <DocumentImageFilter>[
      DocumentImageFilter.grayscale,
      DocumentImageFilter.blackWhite,
      DocumentImageFilter.highContrast,
      DocumentImageFilter.sharpen,
    ]) {
      final decoded = img.decodeImage(
        applyDocumentImageFilter(sourceBytes: sampleImage(), filter: filter),
      )!;
      final pixel = decoded.getPixel(0, 0);
      expect(pixel.r, pixel.g, reason: '$filter should be grayscale');
      expect(pixel.g, pixel.b, reason: '$filter should be grayscale');
    }
  });

  test('black-and-white filter thresholds luminance', () {
    final decoded = img.decodeImage(
      applyDocumentImageFilter(
        sourceBytes: sampleImage(),
        filter: DocumentImageFilter.blackWhite,
      ),
    )!;
    final pixel = decoded.getPixel(0, 0);
    expect(pixel.r == 0 || pixel.r == 255, isTrue);
  });

  test('original filter preserves the source bytes', () {
    final source = sampleImage();
    expect(
      applyDocumentImageFilter(
        sourceBytes: source,
        filter: DocumentImageFilter.original,
      ),
      same(source),
    );
  });

  test('processScannedImage accepts a filter', () {
    final bytes = processScannedImage(
      sourceBytes: sampleImage(),
      crop: const Rect.fromLTWH(0, 0, 1, 1),
      filter: DocumentImageFilter.blackWhite,
    );
    final pixel = img.decodeImage(bytes)!.getPixel(0, 0);
    expect(pixel.r == 0 || pixel.r == 255, isTrue);
  });

  test('rejects bytes that are not an image', () {
    expect(
      () => processScannedImage(
        sourceBytes: Uint8List.fromList(<int>[1, 2, 3]),
        crop: const Rect.fromLTWH(0, 0, 1, 1),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => applyDocumentImageFilter(
        sourceBytes: Uint8List.fromList(<int>[1, 2, 3]),
        filter: DocumentImageFilter.grayscale,
      ),
      throwsA(isA<FormatException>()),
    );
  });
}
