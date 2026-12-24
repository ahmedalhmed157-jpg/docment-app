import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Four page corners in normalized image coordinates (0.0–1.0), ordered
/// top-left, top-right, bottom-right, bottom-left.
class PageCorners {
  const PageCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final math.Point<double> topLeft;
  final math.Point<double> topRight;
  final math.Point<double> bottomRight;
  final math.Point<double> bottomLeft;

  List<math.Point<double>> get points => <math.Point<double>>[
    topLeft,
    topRight,
    bottomRight,
    bottomLeft,
  ];

  double get width =>
      (topLeft.distanceTo(topRight) + bottomLeft.distanceTo(bottomRight)) / 2;

  double get height =>
      (topLeft.distanceTo(bottomLeft) + topRight.distanceTo(bottomRight)) / 2;

  /// Rejects degenerate or nonsensical quadrilaterals before warping.
  bool get isValid {
    if (points.any(
      (p) => p.x < -0.02 || p.x > 1.02 || p.y < -0.02 || p.y > 1.02,
    )) {
      return false;
    }
    if (width < 0.18 || height < 0.18) return false;
    if (width * height > 1.05) return false;
    final shoelace = _polygonArea(points);
    return shoelace > 0.08;
  }

  static double _polygonArea(List<math.Point<double>> p) {
    var sum = 0.0;
    for (var i = 0; i < p.length; i++) {
      final next = p[(i + 1) % p.length];
      sum += p[i].x * next.y - next.x * p[i].y;
    }
    return sum.abs() / 2;
  }
}

/// Warps the detected quadrilateral into a clean rectangle and enhances it for
/// OCR. This is the geometry step used by the AI scanner; it never guesses the
/// corners itself.
Uint8List rectifyPage({
  required Uint8List sourceBytes,
  required PageCorners corners,
  bool enhance = true,
  int maxOutputSide = 2000,
}) {
  final source = img.decodeImage(sourceBytes);
  if (source == null) {
    throw const FormatException('The selected image could not be decoded.');
  }
  if (!corners.isValid) {
    throw const FormatException('The detected page outline is not valid.');
  }

  final pixelCorners = corners.points
      .map(
        (p) => math.Point<double>(
          p.x * (source.width - 1),
          p.y * (source.height - 1),
        ),
      )
      .toList(growable: false);

  final width = math.max(64, (corners.width * source.width).round());
  final height = math.max(64, (corners.height * source.height).round());
  final outputScale = math.min(
    1.0,
    maxOutputSide / math.max(width, height).toDouble(),
  );
  final outWidth = math.max(64, (width * outputScale).round());
  final outHeight = math.max(64, (height * outputScale).round());

  // Inverse homography: output rectangle -> detected source quadrilateral.
  final dst = <math.Point<double>>[
    math.Point(0, 0),
    math.Point(outWidth.toDouble(), 0),
    math.Point(outWidth.toDouble(), outHeight.toDouble()),
    math.Point(0, outHeight.toDouble()),
  ];
  final rows = <List<double>>[];
  final rhs = <double>[];
  for (var i = 0; i < 4; i++) {
    final x = dst[i].x;
    final y = dst[i].y;
    final src = pixelCorners[i];
    rows.add(<double>[x, y, 1, 0, 0, 0, -src.x * x, -src.x * y]);
    rhs.add(src.x);
    rows.add(<double>[0, 0, 0, x, y, 1, -src.y * x, -src.y * y]);
    rhs.add(src.y);
  }
  final coefficients = _solveLinearSystem(rows, rhs);
  if (coefficients == null) {
    throw const FormatException('The page could not be rectified.');
  }
  final h = coefficients;

  final rectified = img.Image(width: outWidth, height: outHeight);
  for (var y = 0; y < outHeight; y++) {
    for (var x = 0; x < outWidth; x++) {
      final denominator = h[6] * x + h[7] * y + 1;
      if (denominator.abs() < 1e-6) {
        rectified.setPixelRgb(x, y, 255, 255, 255);
        continue;
      }
      final sx = (h[0] * x + h[1] * y + h[2]) / denominator;
      final sy = (h[3] * x + h[4] * y + h[5]) / denominator;
      final color = _bilinearSample(source, sx, sy);
      rectified.setPixelRgb(x, y, color.r, color.g, color.b);
    }
  }

  final result = enhance
      ? img.contrast(img.grayscale(rectified), contrast: 138)
      : rectified;
  return img.encodeJpg(result, quality: 92);
}

img.Color _bilinearSample(img.Image image, double x, double y) {
  final sx = x.clamp(0.0, (image.width - 1).toDouble());
  final sy = y.clamp(0.0, (image.height - 1).toDouble());
  final x0 = sx.floor();
  final y0 = sy.floor();
  final x1 = math.min(x0 + 1, image.width - 1);
  final y1 = math.min(y0 + 1, image.height - 1);
  final dx = sx - x0;
  final dy = sy - y0;

  final p00 = image.getPixel(x0, y0);
  final p10 = image.getPixel(x1, y0);
  final p01 = image.getPixel(x0, y1);
  final p11 = image.getPixel(x1, y1);
  double channel(double a, double b, double c, double d) =>
      (a * (1 - dx) + b * dx) * (1 - dy) + (c * (1 - dx) + d * dx) * dy;

  return img.ColorRgb8(
    channel(
      p00.r.toDouble(),
      p10.r.toDouble(),
      p01.r.toDouble(),
      p11.r.toDouble(),
    ).round().clamp(0, 255),
    channel(
      p00.g.toDouble(),
      p10.g.toDouble(),
      p01.g.toDouble(),
      p11.g.toDouble(),
    ).round().clamp(0, 255),
    channel(
      p00.b.toDouble(),
      p10.b.toDouble(),
      p01.b.toDouble(),
      p11.b.toDouble(),
    ).round().clamp(0, 255),
  );
}

/// Gaussian elimination with partial pivoting for the 8x8 homography system.
List<double>? _solveLinearSystem(List<List<double>> a, List<double> b) {
  const columns = 8;
  for (var col = 0; col < columns; col++) {
    var pivot = col;
    for (var row = col + 1; row < columns; row++) {
      if (a[row][col].abs() > a[pivot][col].abs()) pivot = row;
    }
    if (a[pivot][col].abs() < 1e-10) return null;
    if (pivot != col) {
      final temporaryRow = a[col];
      a[col] = a[pivot];
      a[pivot] = temporaryRow;
      final temporaryValue = b[col];
      b[col] = b[pivot];
      b[pivot] = temporaryValue;
    }
    final inverse = 1 / a[col][col];
    for (var j = col; j < columns; j++) {
      a[col][j] *= inverse;
    }
    b[col] *= inverse;
    for (var row = 0; row < columns; row++) {
      if (row == col) continue;
      final factor = a[row][col];
      if (factor == 0) continue;
      for (var j = col; j < columns; j++) {
        a[row][j] -= factor * a[col][j];
      }
      b[row] -= factor * b[col];
    }
  }
  return b;
}
