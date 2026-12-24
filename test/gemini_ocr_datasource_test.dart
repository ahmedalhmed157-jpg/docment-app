import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/config/app_config.dart';
import 'package:ocr_app/core/error/failures.dart';
import 'package:ocr_app/features/ocr_scanner/data/datasources/gemini_ocr_datasource.dart';
import 'package:ocr_app/features/ocr_scanner/domain/entities/ocr_result.dart';

void main() {
  test('the deployed OCR proxy is configured by default', () {
    expect(
      AppConfig.geminiProxyUrl,
      'https://docment-ocr-proxy.docment-ahmed.workers.dev',
    );
    expect(AppConfig.isOcrConfigured, isTrue);
  });

  test(
    'reports missing Gemini configuration before attempting file access',
    () async {
      const dataSource = GeminiOcrDataSource(apiKey: '', proxyUrl: '');

      await expectLater(
        dataSource.extractText(File('this-file-does-not-need-to-exist.jpg')),
        throwsA(isA<OcrConfigurationFailure>()),
      );
    },
  );

  test('a placeholder key is also treated as unconfigured', () async {
    const dataSource = GeminiOcrDataSource(
      apiKey: 'YOUR_GEMINI_API_KEY',
      proxyUrl: '',
    );

    await expectLater(
      dataSource.extractText(File('this-file-does-not-need-to-exist.jpg')),
      throwsA(isA<OcrConfigurationFailure>()),
    );
  });

  test('a configured proxy replaces the need for a client key', () async {
    const dataSource = GeminiOcrDataSource(
      apiKey: '',
      proxyUrl: 'https://docment-ocr-proxy.docment-ahmed.workers.dev/',
    );

    // Configuration passes, so the next failure is the (expected) missing image.
    await expectLater(
      dataSource.extractText(File('this-file-does-not-need-to-exist.jpg')),
      throwsA(isA<OcrProcessingFailure>()),
    );
  });

  test('an invalid proxy URL is not treated as configuration', () async {
    const dataSource = GeminiOcrDataSource(apiKey: '', proxyUrl: 'not-a-url');

    await expectLater(
      dataSource.extractText(File('this-file-does-not-need-to-exist.jpg')),
      throwsA(isA<OcrConfigurationFailure>()),
    );
  });

  group('proxy URL validation', () {
    test('accepts HTTPS workers and local wrangler dev', () {
      expect(
        AppConfig.isProxyConfigured('https://example.workers.dev'),
        isTrue,
      );
      expect(AppConfig.isProxyConfigured('http://localhost:8787'), isTrue);
      expect(AppConfig.isProxyConfigured(' http://127.0.0.1:8787 '), isTrue);
    });

    test('rejects non-HTTP schemes and plain text', () {
      expect(AppConfig.isProxyConfigured('http://example.com'), isFalse);
      expect(AppConfig.isProxyConfigured('not-a-url'), isFalse);
      expect(AppConfig.isProxyConfigured(''), isFalse);
    });
  });

  group('parseResponse', () {
    const dataSource = GeminiOcrDataSource();

    test('reads the plain text and the structured receipt together', () {
      const raw =
          '{"text":"قهوة 2 × 500\\nالمجموع 1000","is_receipt":true,'
          '"currency":"SAR","items":[{"name":"قهوة","quantity":2,'
          '"unit_price":500,"line_total":1000}],"total":1000}';

      final result = dataSource.parseResponse(raw);

      expect(result, isA<OcrResult>());
      expect(result.text, 'قهوة 2 × 500\nالمجموع 1000');
      expect(result.hasReceipt, isTrue);
      expect(result.receipt!['is_receipt'], isTrue);
      expect(result.receipt!['total'], 1000);
    });

    test('keeps document intelligence for receipts and ordinary documents', () {
      const raw =
          '{"text":"حليب 2 × 1500\\nالمجموع 3000","is_receipt":true,'
          '"currency":"IQD","total":3000,"store":"متجر النموذج",'
          '"purchase_date":"2026-11-25",'
          '"uncertain_fields":["total"]}';
      final receipt = dataSource.parseResponse(raw);
      expect(receipt.smartData!['store'], 'متجر النموذج');
      expect(receipt.smartData!['purchase_date'], '2026-11-25');
      expect(receipt.smartData!['uncertain_fields'], ['total']);

      final contract = dataSource.parseResponse(
        '{"text":"عقد إيجار","is_receipt":false,'
        '"summary":"عقد لمدة سنة",'
        '"important_dates":[{"label":"انتهاء","date":"2027-01-01"}]}',
      );
      expect(contract.receipt, isNull);
      expect(contract.smartData!['summary'], 'عقد لمدة سنة');
      expect(contract.smartData!['important_dates'], isA<List>());
    });

    test('leaves smart data null when the model omits the new keys', () {
      final result = dataSource.parseResponse(
        '{"text":"نص","is_receipt":false}',
      );
      expect(result.smartData, isNull);
    });

    test('strips an optional json code fence', () {
      const raw = '```json\n{"text":"نص عادي","is_receipt":false}\n```';

      final result = dataSource.parseResponse(raw);

      expect(result.text, 'نص عادي');
      expect(result.hasReceipt, isFalse);
    });

    test('keeps a plain text response when the model ignores JSON mode', () {
      final result = dataSource.parseResponse('فاتورة ضريبية\n1000 SAR');

      expect(result.text, 'فاتورة ضريبية\n1000 SAR');
      expect(result.hasReceipt, isFalse);
    });

    test('treats an EMPTY payload as no readable text', () {
      expect(
        () => dataSource.parseResponse('{"text":"EMPTY","is_receipt":false}'),
        throwsA(isA<OcrProcessingFailure>()),
      );
      expect(
        () => dataSource.parseResponse('EMPTY'),
        throwsA(isA<OcrProcessingFailure>()),
      );
    });

    test('drops receipt data when the image is not a purchase receipt', () {
      final result = dataSource.parseResponse(
        '{"text":"عقد إيجار","is_receipt":false,"items":[]}',
      );

      expect(result.text, 'عقد إيجار');
      expect(result.receipt, isNull);
    });
  });
}
