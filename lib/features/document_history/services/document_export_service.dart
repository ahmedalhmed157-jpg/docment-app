import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/platform/app_file.dart';
import 'download_service.dart';
import 'text_pdf_builder.dart';

enum ScanImageFormat { jpg, png }

enum DocumentTextFormat { txt, doc, pdf }

class DocumentExportService {
  const DocumentExportService();

  /// Exports [text] as TXT, DOC (HTML-based Word file) or a PDF rendered from
  /// text. A copy is always stored in the local downloads folder before the
  /// optional platform "save as" dialog is shown.
  ///
  /// [dialogTitle] is supplied by the caller (localized UI). When omitted, a
  /// short neutral English fallback is used.
  Future<bool> exportTextDocument({
    required String text,
    required String fileName,
    required DocumentTextFormat format,
    String? dialogTitle,
  }) async {
    if (text.trim().isEmpty) return false;

    final safeName = _withoutExtension(fileName);
    final Uint8List bytes;
    final String extension;
    final String title;

    switch (format) {
      case DocumentTextFormat.txt:
        bytes = Uint8List.fromList(utf8.encode(text));
        extension = 'txt';
        title = dialogTitle ?? 'Download extracted text';
        break;
      case DocumentTextFormat.doc:
        bytes = _buildDocBytes(text, safeName);
        extension = 'doc';
        title = dialogTitle ?? 'Download document';
        break;
      case DocumentTextFormat.pdf:
        bytes = await const TextPdfBuilder().build(text: text, title: safeName);
        extension = 'pdf';
        title = dialogTitle ?? 'Download text as PDF';
        break;
    }

    return _saveAndOffer(
      bytes: bytes,
      fileName: safeName,
      extension: extension,
      dialogTitle: title,
    );
  }

  /// Saves one scanned page as JPG or PNG.
  Future<bool> exportScanImage({
    required String imagePath,
    required String fileName,
    required ScanImageFormat format,
    String? dialogTitle,
  }) async {
    if (!await appFileExists(imagePath)) {
      throw StateError('Source scan image is missing.');
    }

    final sourceBytes = await readAppFileBytes(imagePath);
    final decoded = img.decodeImage(sourceBytes);
    if (decoded == null) {
      throw const FormatException('Unable to read source scan image.');
    }

    final Uint8List bytes;
    final String extension;
    if (format == ScanImageFormat.png) {
      bytes = Uint8List.fromList(img.encodePng(decoded));
      extension = 'png';
    } else {
      bytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 95));
      extension = 'jpg';
    }

    final provided = dialogTitle?.trim();
    final title = (provided == null || provided.isEmpty)
        ? (format == ScanImageFormat.png
              ? 'Save scan image as PNG'
              : 'Save scan image as JPG')
        : provided;

    return _saveAndOffer(
      bytes: bytes,
      fileName: _withoutExtension(fileName),
      extension: extension,
      dialogTitle: title,
    );
  }

  /// Builds a multi-page A4 PDF from scanned page images.
  Future<bool> exportScannedPagesToPdf({
    required List<String> imagePaths,
    required String fileName,
    String? dialogTitle,
  }) async {
    if (imagePaths.isEmpty) return false;

    final document = pw.Document(compress: true);
    for (final path in imagePaths) {
      if (!await appFileExists(path)) {
        throw StateError('One of the scan images is missing.');
      }

      final sourceBytes = await readAppFileBytes(path);
      final decoded = img.decodeImage(sourceBytes);
      if (decoded == null) {
        throw const FormatException(
          'Unable to read one of the scan images for PDF export.',
        );
      }
      final jpgBytes = Uint8List.fromList(img.encodeJpg(decoded, quality: 94));
      final pageImage = pw.MemoryImage(jpgBytes);

      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (_) =>
              pw.Center(child: pw.Image(pageImage, fit: pw.BoxFit.contain)),
        ),
      );
    }

    final provided = dialogTitle?.trim();
    final title = (provided == null || provided.isEmpty)
        ? 'Download scan as PDF'
        : provided;

    return _saveAndOffer(
      bytes: await document.save(),
      fileName: _withoutExtension(fileName),
      extension: 'pdf',
      dialogTitle: title,
    );
  }

  Future<bool> _saveAndOffer({
    required Uint8List bytes,
    required String fileName,
    required String extension,
    required String dialogTitle,
  }) async {
    final finalName = _withExtension(fileName, extension);

    // Keep a local copy so Library > Downloads always reflects the export.
    // The local Downloads folder is the source of truth; without it the export
    // did not happen, even if a platform dialog would have succeeded.
    try {
      await const DownloadService().saveBytes(
        bytes: bytes,
        fileName: fileName,
        extension: extension,
      );
    } catch (_) {
      return false;
    }

    // Then offer the platform save dialog. Cancelling it does not discard the
    // local copy, so the export is still considered successful.
    try {
      await FilePicker.saveFile(
        dialogTitle: dialogTitle,
        fileName: finalName,
        bytes: bytes,
      );
    } catch (_) {
      // Some platforms do not implement the save dialog; the local copy is
      // enough for the app's Downloads section.
    }

    return true;
  }

  Uint8List _buildDocBytes(String text, String title) {
    final direction = _isArabic(text) ? 'rtl' : 'ltr';
    final escapedTitle = const HtmlEscape().convert(title);
    final escapedText = const HtmlEscape().convert(text);
    final html =
        '''<!DOCTYPE html>
<html dir="$direction">
<head>
<meta charset="utf-8">
<title>$escapedTitle</title>
<style>
body { font-family: "Segoe UI", "Noto Naskh Arabic", Arial, sans-serif; direction: $direction; padding: 28px; color: #111827; }
h1 { font-size: 20pt; margin-bottom: 14px; }
pre { font-family: inherit; font-size: 13pt; line-height: 1.7; white-space: pre-wrap; }
</style>
</head>
<body>
<h1>$escapedTitle</h1>
<pre>$escapedText</pre>
</body>
</html>''';
    // Word detects UTF-8 reliably when the file starts with a BOM.
    return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode(html)]);
  }

  bool _isArabic(String text) {
    final arabic = RegExp(
      r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
    ).allMatches(text).length;
    final latin = RegExp(r'[A-Za-z]').allMatches(text).length;
    return arabic >= latin && arabic > 0;
  }

  String _withExtension(String name, String extension) {
    final base = _withoutExtension(name);
    return '$base.$extension';
  }

  String _withoutExtension(String name) {
    final cleaned = name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    var base = cleaned.isEmpty ? 'document' : cleaned;
    final lastDot = base.lastIndexOf('.');
    if (lastDot > 0) base = base.substring(0, lastDot);
    return base.length > 80 ? base.substring(0, 80) : base;
  }
}
