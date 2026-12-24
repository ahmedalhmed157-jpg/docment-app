import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../../core/config/app_config.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/platform/app_file.dart';
import '../../domain/entities/ocr_result.dart';

class GeminiOcrDataSource {
  /// Total budget for the request and its response body, independent of the
  /// shorter TCP connection timeout.
  static const Duration _requestTimeout = Duration(seconds: 45);

  /// One request returns both the readable text and, for receipts, a small
  /// structured table. Asking for JSON up front is what keeps receipt numbers,
  /// dates, phones and footers out of the financial calculation.
  static const String _receiptPrompt =
      'Read this image and return ONLY a JSON object (no markdown, no code '
      'fences) with this shape:\n'
      '{"text":"all visible text with original line breaks",'
      '"is_receipt":true|false,"currency":"symbol or null",'
      '"items":[{"name":"item","quantity":2,"unit_price":500,'
      '"line_total":1000}],"subtotal":0,"tax":0,"discount":0,'
      '"total":0,"change":0,"store":"seller or shop name or null",'
      '"purchase_date":"YYYY-MM-DD or null",'
      '"uncertain_fields":["field names you could not read confidently"],'
      '"important_dates":[{"label":"warranty expiry","date":"YYYY-MM-DD"}],'
      '"summary":"one or two sentences with the key information"}\n'
      'Rules: If this is not a purchase receipt or invoice, set is_receipt to '
      'false and items to an empty list. For receipts, include ONLY purchased '
      'products or services as items. NEVER include the receipt/invoice '
      'number, date, time, phone, address, barcode, card number, cashier, '
      'table number, page number or any other metadata as an item. quantity '
      'is the number of units, unit_price is the price of one unit, and '
      'line_total is quantity multiplied by unit_price (or the printed line '
      'total). Use plain numbers without currency symbols or thousands '
      'separators; use null when a value is not printed. Keep Arabic text in '
      'Arabic. store is the seller name and purchase_date is the date of the '
      'purchase, never the receipt number. important_dates contains only '
      'dates that matter to the user, such as warranty expiry or a due '
      'invoice; leave it empty when none are printed. uncertain_fields lists '
      'only the fields whose value you could not read with confidence, using '
      'names such as total, store or items[2].unit_price; do not list fields '
      'that are absent from the image. summary is a short neutral summary of '
      'the document, including its dates and amounts when present. If there '
      'is no readable text, return {"text":"EMPTY",'
      '"is_receipt":false}.\n'
      'Return ONLY the JSON object.';

  final String apiKey;

  /// Optional proxy endpoint. When configured, the key is never sent from the
  /// app: the worker injects it server-side and forwards to Gemini.
  final String proxyUrl;
  final List<String> models;

  /// Optional model to try before [models] (useful for pinning a working
  /// endpoint without editing the fallback list).
  final String? firstModel;

  const GeminiOcrDataSource({
    this.apiKey = AppConfig.geminiApiKey,
    this.proxyUrl = AppConfig.geminiProxyUrl,
    // Fast, generally available lite endpoints first; larger Flash models are
    // kept as upgrades and often return 503 during peak demand.
    this.models = const [
      'gemini-flash-lite-latest',
      'gemini-3.5-flash-lite',
      'gemini-3.8-flash',
      'gemini-3.5-flash',
      'gemini-3.6-flash',
      'gemini-flash-latest',
    ],
    this.firstModel,
  });

  List<String> get _effectiveModels {
    final preferred = firstModel?.trim();
    if (preferred == null || preferred.isEmpty) return models;
    return <String>[preferred, ...models.where((model) => model != preferred)];
  }

  String _detectMimeType(String path, List<int> bytes) {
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
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  /// Plain-text convenience wrapper for callers that do not need the
  /// structured receipt payload.
  Future<String> extractText(AppFile imageFile) async =>
      (await extract(imageFile)).text;

  Future<OcrResult> extract(AppFile imageFile) async {
    final useProxy = AppConfig.isProxyConfigured(proxyUrl);
    if (!useProxy && !AppConfig.isConfigured(apiKey)) {
      throw const OcrConfigurationFailure();
    }
    final requestUri = useProxy
        ? Uri.parse(AppConfig.normalizeProxyUrl(proxyUrl))
        : null;

    if (!await appFileExists(imageFile.path)) {
      throw const OcrProcessingFailure('Image file is missing.');
    }

    final bytes = await imageFile.readAsBytes();
    final mimeType = _detectMimeType(appFileName(imageFile.path), bytes);
    final base64Image = base64Encode(bytes);

    final client = http.Client();

    try {
      // Every model gets one attempt. A busy, retired or slow model must not
      // block the rest of the list; the last failure is reported only when all
      // models have failed.
      Failure? lastFailure;

      for (final model in _effectiveModels) {
        try {
          final uri =
              requestUri ??
              Uri.parse(
                'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
              );

          final generationConfig = <String, dynamic>{
            'temperature': 0.0,
            'responseMimeType': 'application/json',
            if (!model.contains('lite'))
              'thinkingConfig': {'thinkingBudget': 0},
          };
          final contents = <Map<String, dynamic>>[
            {
              'parts': [
                {'text': _receiptPrompt},
                {
                  'inline_data': {'mime_type': mimeType, 'data': base64Image},
                },
              ],
            },
          ];

          // The worker reads `model` and injects the secret key; direct calls
          // keep the existing Gemini URL shape with no model key in the body.
          final payload = jsonEncode(<String, dynamic>{
            if (useProxy) 'model': model,
            'contents': contents,
            'generationConfig': generationConfig,
          });

          final response = await client
              .post(
                uri,
                headers: const <String, String>{
                  'Content-Type': 'application/json',
                },
                body: payload,
              )
              .timeout(_requestTimeout);
          final responseBody = utf8.decode(response.bodyBytes);

          if (response.statusCode != 200) {
            lastFailure = _failureForStatus(response.statusCode);
            continue;
          }

          final Map<String, dynamic> data =
              jsonDecode(responseBody) as Map<String, dynamic>;
          final candidates = data['candidates'] as List<dynamic>?;

          if (candidates == null || candidates.isEmpty) {
            throw const OcrProcessingFailure(_noTextMessage);
          }

          final content = candidates.first['content'] as Map<String, dynamic>?;
          final parts = content?['parts'] as List<dynamic>?;

          final buffer = StringBuffer();
          if (parts != null) {
            for (final part in parts) {
              if (part is Map<String, dynamic> && part['text'] is String) {
                buffer.write(part['text'] as String);
              }
            }
          }

          final cleanedText = buffer.toString().trim();
          if (cleanedText.isEmpty) {
            throw const OcrProcessingFailure(_noTextMessage);
          }

          // First successful parse wins; no further models are attempted.
          return parseResponse(cleanedText);
        } on Failure catch (failure) {
          lastFailure = failure;
        } on http.ClientException {
          lastFailure = const NetworkFailure();
        } on TimeoutException {
          lastFailure = const NetworkFailure(
            'The text recognition request timed out. Please try again.',
          );
        } catch (_) {
          lastFailure = const OcrProcessingFailure(
            'The text in the image could not be read.',
          );
        }
      }

      if (lastFailure != null) throw lastFailure;
      throw const OcrProcessingFailure(
        'The text recognition service returned no result.',
      );
    } finally {
      client.close();
    }
  }

  /// Parses a response requested in JSON mode. A plain-text response (for
  /// example when a model ignores the JSON contract) is still accepted so
  /// ordinary OCR never breaks only because structured output was requested.
  OcrResult parseResponse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      throw const OcrProcessingFailure(_noTextMessage);
    }

    Object? decoded;
    try {
      decoded = jsonDecode(_unwrapJson(text));
    } catch (_) {
      return _fromPlainText(text);
    }

    if (decoded is! Map<String, dynamic>) return _fromPlainText(text);

    final modelText = decoded['text'];
    if (modelText is! String ||
        modelText.trim().isEmpty ||
        modelText.trim() == 'EMPTY') {
      throw const OcrProcessingFailure(_noTextMessage);
    }

    // Only a real receipt is forwarded to the finance parser. All other
    // metadata keys the model may emit are ignored there by construction.
    final receipt = decoded['is_receipt'] == true
        ? Map<String, dynamic>.from(decoded)
        : null;

    // Smart metadata is useful for every document, not just receipts. Old
    // responses simply omit these keys, so the map stays null in that case.
    final smartKeys = const <String>[
      'store',
      'purchase_date',
      'uncertain_fields',
      'important_dates',
      'summary',
    ];
    final extracted = <String, dynamic>{};
    for (final key in smartKeys) {
      if (decoded.containsKey(key)) extracted[key] = decoded[key];
    }
    final Map<String, dynamic>? smartData = extracted.isEmpty
        ? null
        : Map<String, dynamic>.from(extracted);

    return OcrResult(
      text: modelText.trim(),
      receipt: receipt,
      smartData: smartData,
    );
  }

  static const String _noTextMessage =
      'No readable text was found in the image.';

  /// Removes an optional ```json ... ``` fence some models add despite being
  /// told not to.
  String _unwrapJson(String text) {
    if (!text.startsWith('```')) return text;
    final body = text.replaceFirst(RegExp(r'^```(?:json)?\s*'), '').trim();
    final closing = body.lastIndexOf('```');
    if (closing <= 0) return body;
    return body.substring(0, closing).trim();
  }

  OcrResult _fromPlainText(String text) {
    if (text == 'EMPTY') {
      throw const OcrProcessingFailure(_noTextMessage);
    }
    return OcrResult(text: text);
  }

  Failure _failureForStatus(int statusCode) {
    if (statusCode == 400 || statusCode == 404) {
      return OcrConfigurationFailure(
        'Text recognition configuration error (HTTP $statusCode).',
      );
    }
    if (statusCode == 429 || (statusCode >= 500 && statusCode < 600)) {
      return OcrRateLimitFailure(
        'Text recognition service unavailable (HTTP $statusCode).',
      );
    }
    return OcrProcessingFailure(
      'Text recognition request failed (HTTP $statusCode).',
    );
  }
}
