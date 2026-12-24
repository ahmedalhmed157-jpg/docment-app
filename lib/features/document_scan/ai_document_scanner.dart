import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;

import '../../core/config/app_config.dart';
import 'document_page_rectifier.dart';

/// AI-powered document scanner for platforms without ML Kit (Web).
///
/// Gemini Vision identifies the four page corners in the photo; the geometry is
/// then rectified locally with a homography. Requests go through the same
/// Cloudflare Worker used for OCR, so the API key never reaches the browser.
class AiDocumentScanner {
  AiDocumentScanner({
    http.Client? client,
    String? proxyUrl,
    this.models = const <String>[
      'gemini-flash-lite-latest',
      'gemini-3.5-flash-lite',
    ],
  }) : _client = client ?? http.Client(),
       proxyUrl = proxyUrl ?? AppConfig.geminiProxyUrl;

  static const Duration requestTimeout = Duration(seconds: 45);

  static const String cornerPrompt =
      'You are a precise document scanner. Look at this photo and find the four '
      'corners of the main rectangular document, page, paper or receipt. '
      'Return ONLY a JSON object (no markdown, no code fences) with this shape:\n'
      '{"corners":[{"x":0,"y":0},{"x":1000,"y":0},{"x":1000,"y":1000},{"x":0,"y":1000}]}\n'
      'x and y are coordinates on a 0-1000 scale: x = round(pixel_x / image_width * 1000), '
      'y = round(pixel_y / image_height * 1000). '
      'Order the corners top-left, top-right, bottom-right, bottom-left, following the '
      'visible edges of the paper even when it is tilted, rotated or seen in perspective. '
      'Do not use the image borders unless the paper actually reaches them. '
      'If there is no clear document, return {"corners":[]}.';

  final http.Client _client;

  /// Proxy endpoint; when unset on Web the caller falls back to manual crop.
  final String proxyUrl;
  final List<String> models;

  /// Returns the detected page corners, or `null` when AI detection is
  /// unavailable or the image contains no confident page outline.
  Future<PageCorners?> detectCorners(Uint8List imageBytes) async {
    if (!AppConfig.isProxyConfigured(proxyUrl)) return null;
    final encodedImage = base64Encode(imageBytes);
    final mimeType = _detectMimeType(imageBytes);
    final uri = Uri.parse(AppConfig.normalizeProxyUrl(proxyUrl));

    for (final model in models) {
      try {
        final payload = <String, dynamic>{
          'model': model,
          'contents': <Map<String, dynamic>>[
            <String, dynamic>{
              'parts': <Map<String, dynamic>>[
                <String, dynamic>{'text': cornerPrompt},
                <String, dynamic>{
                  'inline_data': <String, dynamic>{
                    'mime_type': mimeType,
                    'data': encodedImage,
                  },
                },
              ],
            },
          ],
          'generationConfig': <String, dynamic>{
            'temperature': 0.0,
            'responseMimeType': 'application/json',
          },
        };
        final response = await _client
            .post(
              uri,
              headers: const <String, String>{
                'Content-Type': 'application/json',
              },
              body: jsonEncode(payload),
            )
            .timeout(requestTimeout);
        if (response.statusCode != 200) continue;

        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        final text = _extractText(decoded);
        if (text == null) continue;
        final corners = parseCornerResponse(text);
        if (corners != null) return corners;
      } catch (_) {
        // Try the next model; a busy or malformed response is not fatal.
      }
    }
    return null;
  }

  /// Detects the page with AI and returns a rectified, enhanced page image.
  /// Returns `null` so the UI can offer manual cropping instead.
  Future<Uint8List?> scanPage(
    Uint8List sourceBytes, {
    bool enhance = true,
  }) async {
    // Detection only needs layout, so send a smaller copy: faster uploads and
    // fewer vision tokens. The rectification still uses the full-resolution
    // original for maximum OCR quality.
    final corners = await detectCorners(_downscaleForDetection(sourceBytes));
    if (corners == null) return null;
    return rectifyPage(
      sourceBytes: sourceBytes,
      corners: corners,
      enhance: enhance,
    );
  }

  static Uint8List _downscaleForDetection(Uint8List bytes) {
    const maxSide = 1400;
    final decoded = img.decodeImage(bytes);
    if (decoded == null || math.max(decoded.width, decoded.height) <= maxSide) {
      return bytes;
    }
    final scale = maxSide / math.max(decoded.width, decoded.height);
    final resized = img.copyResize(
      decoded,
      width: math.max(1, (decoded.width * scale).round()),
      height: math.max(1, (decoded.height * scale).round()),
    );
    return img.encodeJpg(resized, quality: 85);
  }

  void close() => _client.close();

  static String? _extractText(Object? decoded) {
    if (decoded is! Map<String, dynamic>) return null;
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map<String, dynamic>) return null;
    final content = first['content'];
    if (content is! Map<String, dynamic>) return null;
    final parts = content['parts'];
    if (parts is! List) return null;
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map<String, dynamic> && part['text'] is String) {
        buffer.write(part['text'] as String);
      }
    }
    final text = buffer.toString().trim();
    return text.isEmpty ? null : text;
  }

  static String _detectMimeType(List<int> bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return 'image/png';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }
}

/// Parses the model's corner JSON. Gemini sometimes answers with 0–1 floats and
/// sometimes with 0–1000 integers, so both conventions are accepted.
PageCorners? parseCornerResponse(String raw) {
  var text = raw.trim();
  if (text.startsWith('```')) {
    text = text.replaceFirst(RegExp(r'^```(?:json)?\s*'), '').trim();
    final closing = text.lastIndexOf('```');
    if (closing > 0) text = text.substring(0, closing).trim();
  }

  Object? decoded;
  try {
    decoded = jsonDecode(text);
  } catch (_) {
    return null;
  }
  if (decoded is! Map<String, dynamic>) return null;
  final corners = decoded['corners'];
  if (corners is! List || corners.length != 4) return null;

  final points = <math.Point<double>>[];
  for (final item in corners) {
    if (item is! Map<String, dynamic>) return null;
    final x = _normalizeCoordinate(item['x']);
    final y = _normalizeCoordinate(item['y']);
    if (x == null || y == null) return null;
    points.add(math.Point<double>(x, y));
  }
  final result = PageCorners(
    topLeft: points[0],
    topRight: points[1],
    bottomRight: points[2],
    bottomLeft: points[3],
  );
  return result.isValid ? result : null;
}

double? _normalizeCoordinate(Object? value) {
  final number = switch (value) {
    final num n => n.toDouble(),
    final String s => double.tryParse(s),
    _ => null,
  };
  if (number == null || number.isNaN || number.isInfinite) return null;
  var normalized = number;
  if (normalized > 1.0) normalized /= 1000.0;
  if (normalized < -0.02 || normalized > 1.02) return null;
  return normalized.clamp(0.0, 1.0);
}
