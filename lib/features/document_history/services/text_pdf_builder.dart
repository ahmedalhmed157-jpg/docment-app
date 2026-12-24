import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Renders UTF-8 text into page images with Flutter's text engine and then
/// wraps those images in a PDF. Rendering through Flutter guarantees correct
/// Arabic shaping and bidirectional text, which the basic PDF fonts cannot do.
class TextPdfBuilder {
  const TextPdfBuilder();

  static const int _pageWidth = 1240;
  static const int _pageHeight = 1754;
  static const double _horizontalMargin = 72;
  static const double _topMargin = 78;
  static const double _bottomMargin = 96;
  static const double _fontSize = 26;

  Future<Uint8List> build({required String text, String? title}) async {
    final content = text.trim().isEmpty ? (title ?? '') : text;
    final pages = await _renderPages(content);
    final document = pw.Document(compress: true);

    for (final bytes in pages) {
      final image = pw.MemoryImage(bytes);
      document.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(image, fit: pw.BoxFit.fill),
        ),
      );
    }

    return document.save();
  }

  Future<List<Uint8List>> _renderPages(String text) async {
    final direction = _isArabic(text) ? TextDirection.rtl : TextDirection.ltr;
    final paragraphBuilder =
        ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textDirection: direction,
            fontSize: _fontSize,
            height: 1.7,
            textAlign: direction == TextDirection.rtl
                ? ui.TextAlign.right
                : ui.TextAlign.left,
          ),
        )..pushStyle(
          ui.TextStyle(
            color: const ui.Color(0xFF111111),
            fontSize: _fontSize,
            height: 1.7,
          ),
        );
    paragraphBuilder.addText(text);
    final paragraph = paragraphBuilder.build()
      ..layout(
        const ui.ParagraphConstraints(
          width: _pageWidth - (_horizontalMargin * 2),
        ),
      );

    final metrics = paragraph.computeLineMetrics();
    const contentHeight = _pageHeight - _topMargin - _bottomMargin;
    final pageStarts = <double>[0];
    var usedHeight = 0.0;
    for (final line in metrics) {
      if (usedHeight + line.height > contentHeight && usedHeight > 0) {
        pageStarts.add(usedHeight);
        usedHeight = 0;
      }
      usedHeight += line.height;
    }

    final pages = <Uint8List>[];
    for (var index = 0; index < pageStarts.length; index++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final pageRect = Rect.fromLTWH(
        0,
        0,
        _pageWidth.toDouble(),
        _pageHeight.toDouble(),
      );
      canvas.drawRect(pageRect, Paint()..color = const Color(0xFFFFFFFF));

      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(
          _horizontalMargin,
          _topMargin,
          _pageWidth - (_horizontalMargin * 2),
          contentHeight,
        ),
      );
      canvas.translate(_horizontalMargin, _topMargin - pageStarts[index]);
      canvas.drawParagraph(paragraph, Offset.zero);
      canvas.restore();

      _drawPageNumber(canvas, index + 1, pageStarts.length);

      final picture = recorder.endRecording();
      final image = await picture.toImage(_pageWidth, _pageHeight);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      picture.dispose();
      image.dispose();
      if (data != null) {
        pages.add(data.buffer.asUint8List());
      }
    }

    return pages;
  }

  void _drawPageNumber(Canvas canvas, int page, int total) {
    final painter = TextPainter(
      text: TextSpan(
        text: '$page / $total',
        style: const TextStyle(
          color: Color(0xFF6F7785),
          fontSize: 18,
          fontWeight: FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      Offset(
        (_pageWidth - painter.width) / 2,
        _pageHeight - _bottomMargin + 34,
      ),
    );
    painter.dispose();
  }

  bool _isArabic(String text) {
    final arabic = RegExp(
      r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
    ).allMatches(text).length;
    final latin = RegExp(r'[A-Za-z]').allMatches(text).length;
    return arabic >= latin && arabic > 0;
  }
}
