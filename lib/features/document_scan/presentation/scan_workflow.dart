import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass.dart';
import '../document_scan_service.dart';
import 'pages/scan_result_page.dart';

/// Shared camera/gallery scanning flow used by both Home and the Scan tab.
class ScanWorkflow {
  ScanWorkflow._();

  static Future<List<String>?> capture(BuildContext context) async {
    if (kIsWeb) {
      // Scanner is an app-only feature; the web bundle must not carry a
      // browser scanner library at all.
      if (context.mounted) {
        AppSnack.show(context, context.strings.scanWebUnavailable);
      }
      return null;
    }
    try {
      final images = await const DocumentScanService().scan(
        ScanInputSource.camera,
      );
      // An empty list means the user closed the scanner without saving.
      if (images.isEmpty) return null;
      return images;
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, context.strings.imagePickFailed, error: true);
      }
      return null;
    }
  }

  static Future<List<String>?> importFromGallery(BuildContext context) async {
    if (kIsWeb) {
      if (context.mounted) {
        AppSnack.show(context, context.strings.scanWebUnavailable);
      }
      return null;
    }

    var dialogVisible = true;
    showGlassDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const GlassDialog(
        content: SizedBox(
          height: 64,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    );

    try {
      final images = await const DocumentScanService().scan(
        ScanInputSource.gallery,
      );
      return images;
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, context.strings.imagePickFailed, error: true);
      }
      return null;
    } finally {
      if (dialogVisible && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        dialogVisible = false;
      }
    }
  }

  /// Opens the scanner camera and pushes the result page.
  static Future<void> scanWithCamera(BuildContext context) async {
    final images = await capture(context);
    if (images == null || !context.mounted) return;
    await openResult(context, images);
  }

  /// Opens the scanner gallery flow and pushes the result page.
  static Future<void> scanFromGallery(BuildContext context) async {
    final images = await importFromGallery(context);
    if (images == null || images.isEmpty || !context.mounted) return;
    await openResult(context, images);
  }

  static Future<void> openResult(
    BuildContext context,
    List<String> images, {
    String source = 'scan',
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanResultPage(imagePaths: images, source: source),
      ),
    );
  }
}
