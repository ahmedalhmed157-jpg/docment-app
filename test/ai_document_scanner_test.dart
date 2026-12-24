import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'package:ocr_app/features/document_scan/ai_document_scanner.dart';
import 'package:ocr_app/features/document_scan/document_page_rectifier.dart';

void main() {
  Uint8List documentBytes() {
    final image = img.Image(width: 400, height: 400);
    img.fill(image, color: img.ColorRgb8(25, 25, 25));
    img.fillRect(
      image,
      x1: 60,
      y1: 40,
      x2: 340,
      y2: 360,
      color: img.ColorRgb8(250, 250, 250),
    );
    return img.encodeJpg(image, quality: 95);
  }

  String geminiResponse(String cornersJson) => jsonEncode(<String, dynamic>{
    'candidates': <dynamic>[
      <String, dynamic>{
        'content': <String, dynamic>{
          'parts': <dynamic>[
            <String, dynamic>{'text': cornersJson},
          ],
        },
      },
    ],
  });

  group('parseCornerResponse', () {
    test('accepts the 0-1000 integer format', () {
      final corners = parseCornerResponse(
        '{"corners":[{"x":150,"y":100},{"x":850,"y":100},'
        '{"x":850,"y":900},{"x":150,"y":900}]}',
      );

      expect(corners, isNotNull);
      expect(corners!.topLeft.x, closeTo(0.15, 0.001));
      expect(corners.topLeft.y, closeTo(0.1, 0.001));
      expect(corners.bottomRight.x, closeTo(0.85, 0.001));
      expect(corners.bottomRight.y, closeTo(0.9, 0.001));
    });

    test('accepts 0-1 floats wrapped in a code fence', () {
      final corners = parseCornerResponse(
        '```json\n{"corners":[{"x":0.2,"y":0.1},{"x":0.8,"y":0.12},'
        '{"x":0.82,"y":0.88},{"x":0.18,"y":0.9}]}\n```',
      );

      expect(corners, isNotNull);
      expect(corners!.topLeft.x, closeTo(0.2, 0.001));
      expect(corners.bottomLeft.y, closeTo(0.9, 0.001));
    });

    test('rejects empty, malformed or degenerate outlines', () {
      expect(parseCornerResponse('{"corners":[]}'), isNull);
      expect(parseCornerResponse('not json'), isNull);
      expect(
        parseCornerResponse(
          '{"corners":[{"x":10,"y":10},{"x":12,"y":10},'
          '{"x":12,"y":12},{"x":10,"y":12}]}',
        ),
        isNull,
      );
    });
  });

  group('AiDocumentScanner', () {
    test('sends the image through the proxy and reads AI corners', () async {
      http.Request? captured;
      final client = MockClient((request) async {
        captured = request;
        return http.Response(
          geminiResponse(
            '{"corners":[{"x":150,"y":100},{"x":850,"y":100},'
            '{"x":850,"y":900},{"x":150,"y":900}]}',
          ),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final scanner = AiDocumentScanner(
        client: client,
        proxyUrl: 'https://worker.example.com',
      );
      addTearDown(scanner.close);

      final corners = await scanner.detectCorners(documentBytes());

      expect(corners, isNotNull);
      expect(corners!.topLeft.x, closeTo(0.15, 0.001));
      expect(captured!.url.toString(), 'https://worker.example.com');
      final body = jsonDecode(captured!.body) as Map<String, dynamic>;
      expect(body['model'], 'gemini-flash-lite-latest');
      final contents = body['contents'] as List<dynamic>;
      final parts = contents.first['parts'] as List<dynamic>;
      expect(parts.first['text'], contains('0-1000'));
      expect(parts.last['inline_data']['mime_type'], 'image/jpeg');
    });

    test('scans a page end to end with a mocked AI response', () async {
      final client = MockClient(
        (_) async => http.Response(
          geminiResponse(
            '{"corners":[{"x":150,"y":100},{"x":850,"y":100},'
            '{"x":850,"y":900},{"x":150,"y":900}]}',
          ),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        ),
      );
      final scanner = AiDocumentScanner(
        client: client,
        proxyUrl: 'https://worker.example.com',
      );
      addTearDown(scanner.close);

      final result = await scanner.scanPage(documentBytes());

      expect(result, isNotNull);
      final decoded = img.decodeImage(result!)!;
      expect(decoded.width, closeTo(280, 3));
      expect(decoded.height, closeTo(320, 3));
    });

    test('returns null when the proxy is not configured', () async {
      final client = MockClient((_) async => http.Response('{}', 200));
      final scanner = AiDocumentScanner(client: client, proxyUrl: '');
      addTearDown(scanner.close);

      expect(await scanner.detectCorners(documentBytes()), isNull);
      expect(await scanner.scanPage(documentBytes()), isNull);
    });

    test('tries the next model when the first request fails', () async {
      final models = <String>[];
      final client = MockClient((request) async {
        models.add(
          (jsonDecode(request.body) as Map<String, dynamic>)['model'] as String,
        );
        if (models.length == 1) {
          return http.Response('{"error":"overloaded"}', 503);
        }
        return http.Response(
          geminiResponse(
            '{"corners":[{"x":150,"y":100},{"x":850,"y":100},'
            '{"x":850,"y":900},{"x":150,"y":900}]}',
          ),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      });
      final scanner = AiDocumentScanner(
        client: client,
        proxyUrl: 'https://worker.example.com',
      );
      addTearDown(scanner.close);

      expect(await scanner.detectCorners(documentBytes()), isNotNull);
      expect(models, <String>[
        'gemini-flash-lite-latest',
        'gemini-3.5-flash-lite',
      ]);
    });
  });

  group('rectifyPage', () {
    test('warps detected corners to the page size', () {
      const corners = PageCorners(
        topLeft: math.Point<double>(0.15, 0.1),
        topRight: math.Point<double>(0.85, 0.1),
        bottomRight: math.Point<double>(0.85, 0.9),
        bottomLeft: math.Point<double>(0.15, 0.9),
      );
      final result = rectifyPage(
        sourceBytes: documentBytes(),
        corners: corners,
      );
      final decoded = img.decodeImage(result)!;

      expect(decoded.width, closeTo(280, 3));
      expect(decoded.height, closeTo(320, 3));
    });

    test('rejects invalid outlines', () {
      const corners = PageCorners(
        topLeft: math.Point<double>(0, 0),
        topRight: math.Point<double>(0.01, 0),
        bottomRight: math.Point<double>(0.01, 0.01),
        bottomLeft: math.Point<double>(0, 0.01),
      );
      expect(
        () => rectifyPage(sourceBytes: documentBytes(), corners: corners),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
