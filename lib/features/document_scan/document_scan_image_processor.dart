import 'dart:typed_data';
import 'dart:ui';

import 'package:image/image.dart' as img;

/// Filters available for a scanned page. They are applied on the full-resolution
/// image, not on the scaled preview, so exports and OCR keep the best quality.
enum DocumentImageFilter {
  original,
  grayscale,
  blackWhite,
  highContrast,
  sharpen,
}

/// Crops and lightly enhances a scanned page.
///
/// [crop] is expressed in normalized image coordinates (0.0–1.0) so the same
/// value can be reused when the preview is scaled to any screen size.
Uint8List processScannedImage({
  required Uint8List sourceBytes,
  required Rect crop,
  bool enhance = false,
  DocumentImageFilter filter = DocumentImageFilter.original,
}) {
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('The selected image could not be decoded.');
  }

  final left = (crop.left * decoded.width).round().clamp(0, decoded.width - 1);
  final top = (crop.top * decoded.height).round().clamp(0, decoded.height - 1);
  final right = (crop.right * decoded.width).round().clamp(
    left + 1,
    decoded.width,
  );
  final bottom = (crop.bottom * decoded.height).round().clamp(
    top + 1,
    decoded.height,
  );

  var result = img.copyCrop(
    decoded,
    x: left,
    y: top,
    width: right - left,
    height: bottom - top,
  );

  if (enhance) {
    result = img.contrast(img.grayscale(result), contrast: 135);
  }
  result = _applyDocumentFilter(result, filter);

  return img.encodeJpg(result, quality: 92);
}

/// Applies a document filter without changing the image dimensions.
/// The original preset returns the input untouched to avoid quality loss.
Uint8List applyDocumentImageFilter({
  required Uint8List sourceBytes,
  required DocumentImageFilter filter,
}) {
  if (filter == DocumentImageFilter.original) return sourceBytes;
  final decoded = img.decodeImage(sourceBytes);
  if (decoded == null) {
    throw const FormatException('The selected image could not be decoded.');
  }
  return img.encodeJpg(_applyDocumentFilter(decoded, filter), quality: 92);
}

img.Image _applyDocumentFilter(img.Image source, DocumentImageFilter filter) {
  switch (filter) {
    case DocumentImageFilter.original:
      return source;
    case DocumentImageFilter.grayscale:
      return img.grayscale(source);
    case DocumentImageFilter.blackWhite:
      return img.luminanceThreshold(img.grayscale(source), threshold: 0.58);
    case DocumentImageFilter.highContrast:
      return img.contrast(
        img.grayscale(img.normalize(source, min: 12, max: 242)),
        contrast: 165,
      );
    case DocumentImageFilter.sharpen:
      return img.contrast(
        img.convolution(
          img.grayscale(source),
          filter: <num>[0, -1, 0, -1, 5, -1, 0, -1, 0],
        ),
        contrast: 120,
      );
  }
}
