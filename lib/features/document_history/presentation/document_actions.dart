import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/glass.dart';
import '../../document_scan/presentation/pages/scan_result_page.dart';
import '../data/document_history_service.dart';
import '../data/saved_ocr_document.dart';
import '../services/document_export_service.dart';
import '../services/document_lock_service.dart';
import 'pages/trash_page.dart';
import 'widgets/lock_dialogs.dart';

/// Shared document operations used by Home, History, Library and Trash.
/// Keeping them in one place avoids drifting behaviour.
class DocumentActions {
  DocumentActions._();

  static const DocumentHistoryService _history = DocumentHistoryService();
  static const DocumentExportService _export = DocumentExportService();

  static Future<void> open(
    BuildContext context,
    SavedOcrDocument document, {
    VoidCallback? onChanged,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ScanResultPage(
          imagePaths: document.imagePaths,
          documentId: document.id,
          documentTitle: document.title,
          initialExtractedTexts: document.extractedTexts,
          source: document.source,
        ),
      ),
    );
    onChanged?.call();
  }

  static Future<void> exportDocument(
    BuildContext context,
    SavedOcrDocument document,
    DocumentTextFormat format,
  ) async {
    final strings = context.strings;
    if (!document.hasText) {
      AppSnack.show(context, strings.exportEmptyText, error: true);
      return;
    }
    if (!await verifyDocumentCode(context, document)) return;
    if (!context.mounted) return;

    try {
      final saved = await _export.exportTextDocument(
        text: document.combinedText,
        fileName: sanitizeFileName(document.title),
        format: format,
        dialogTitle: strings.exportMenu,
      );
      if (!context.mounted) return;
      AppSnack.show(
        context,
        saved ? strings.exportSuccess : strings.exportFailed,
        error: !saved,
      );
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.exportFailed, error: true);
      }
    }
  }

  static Future<void> exportImagesPdf(
    BuildContext context,
    SavedOcrDocument document,
  ) async {
    final strings = context.strings;
    if (document.imagePaths.isEmpty) {
      AppSnack.show(context, strings.noImages, error: true);
      return;
    }
    if (!await verifyDocumentCode(context, document)) return;
    if (!context.mounted) return;
    try {
      final saved = await _export.exportScannedPagesToPdf(
        imagePaths: document.imagePaths,
        fileName: sanitizeFileName(document.title),
        dialogTitle: strings.exportImagesPdf,
      );
      if (!context.mounted) return;
      AppSnack.show(
        context,
        saved ? strings.exportSuccess : strings.exportFailed,
        error: !saved,
      );
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.exportFailed, error: true);
      }
    }
  }

  static Future<void> copyText(
    BuildContext context,
    SavedOcrDocument document,
  ) async {
    final strings = context.strings;
    if (!document.hasText) {
      AppSnack.show(context, strings.exportEmptyText, error: true);
      return;
    }
    if (!await verifyDocumentCode(context, document)) return;
    if (!context.mounted) return;
    await Clipboard.setData(ClipboardData(text: document.combinedText));
    if (context.mounted) {
      AppSnack.show(context, strings.copiedText);
    }
  }

  static Future<void> toggleLock(
    BuildContext context,
    SavedOcrDocument document, {
    VoidCallback? onChanged,
  }) async {
    final strings = context.strings;
    try {
      if (document.isLocked) {
        if (!await verifyDocumentCode(context, document)) return;
        final updated = await _history.setLockCode(document.id, null);
        if (!context.mounted) return;
        if (!updated) {
          AppSnack.show(context, strings.saveFailed, error: true);
          return;
        }
        AppSnack.show(context, strings.fileUnlocked);
      } else {
        final code = await showCodeDialog(
          context,
          title: strings.addCode,
          message: strings.lockConfirm,
          confirm: true,
        );
        if (code == null) return;
        final hash = const DocumentLockService().generateHash(code);
        final updated = await _history.setLockCode(document.id, hash);
        if (!context.mounted) return;
        if (!updated) {
          AppSnack.show(context, strings.saveFailed, error: true);
          return;
        }
        AppSnack.show(context, strings.fileLocked);
      }
      onChanged?.call();
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.saveFailed, error: true);
      }
    }
  }

  static Future<void> toggleSaved(
    BuildContext context,
    SavedOcrDocument document, {
    VoidCallback? onChanged,
  }) async {
    final strings = context.strings;
    try {
      final updated = await _history.setSaved(document.id, !document.isSaved);
      if (!context.mounted) return;
      if (updated == null) {
        AppSnack.show(context, strings.saveFailed, error: true);
        return;
      }
      AppSnack.show(
        context,
        updated.isSaved ? strings.savedToLibrary : strings.removedFromSaved,
      );
      onChanged?.call();
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.saveFailed, error: true);
      }
    }
  }

  static Future<void> moveToTrash(
    BuildContext context,
    SavedOcrDocument document, {
    VoidCallback? onChanged,
  }) async {
    final strings = context.strings;
    final confirmed = await showConfirmDialog(
      context,
      title: strings.delete,
      message: strings.deleteDocumentConfirm,
      destructive: true,
    );
    if (!confirmed) return;
    try {
      await _history.moveToTrash(document.id);
      if (!context.mounted) return;
      final navigator = Navigator.of(context);
      AppSnack.show(
        context,
        strings.deleteSuccess,
        action: SnackBarAction(
          label: strings.trash,
          textColor: context.colors.primary,
          onPressed: () => navigator.push<void>(
            MaterialPageRoute<void>(builder: (_) => const TrashPage()),
          ),
        ),
      );
      onChanged?.call();
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.operationFailed, error: true);
      }
    }
  }

  static Future<void> showMenu(
    BuildContext context,
    SavedOcrDocument document, {
    VoidCallback? onChanged,
  }) async {
    final strings = context.strings;
    final action = await showGlassModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final colors = sheetContext.colors;
        Widget item(
          String value,
          IconData icon,
          String label, {
          Color? color,
          bool enabled = true,
        }) {
          return ListTile(
            enabled: enabled,
            leading: Icon(icon, color: color ?? colors.primary),
            title: Text(
              label,
              style: TextStyle(
                color: enabled
                    ? (color ?? colors.textPrimary)
                    : colors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
            onTap: enabled ? () => Navigator.pop(sheetContext, value) : null,
          );
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.82,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
                    child: Row(
                      children: [
                        Icon(
                          document.isOcr
                              ? Icons.text_snippet_rounded
                              : Icons.document_scanner_rounded,
                          color: document.isOcr
                              ? colors.primary
                              : colors.secondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            document.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  item('open', Icons.open_in_new_rounded, strings.open),
                  item(
                    'copy',
                    Icons.copy_rounded,
                    strings.copyText,
                    enabled: document.hasText,
                  ),
                  item(
                    'txt',
                    Icons.text_snippet_outlined,
                    '${strings.exportMenu} · ${strings.exportTxt}',
                    enabled: document.hasText,
                  ),
                  item(
                    'doc',
                    Icons.description_outlined,
                    '${strings.exportMenu} · ${strings.exportDoc}',
                    enabled: document.hasText,
                  ),
                  item(
                    'pdf_text',
                    Icons.picture_as_pdf_outlined,
                    '${strings.exportMenu} · ${strings.exportTextPdf}',
                    enabled: document.hasText,
                  ),
                  item(
                    'pdf_images',
                    Icons.collections_bookmark_outlined,
                    '${strings.exportMenu} · ${strings.exportImagesPdf}',
                    enabled: document.imagePaths.isNotEmpty,
                  ),
                  item(
                    'lock',
                    document.isLocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                    document.isLocked ? strings.unlockFile : strings.lockFile,
                  ),
                  item(
                    'save',
                    document.isSaved
                        ? Icons.bookmark_remove_outlined
                        : Icons.bookmark_add_outlined,
                    document.isSaved
                        ? strings.removeFromSaved
                        : strings.saveFile,
                  ),
                  item(
                    'trash',
                    Icons.delete_outline_rounded,
                    strings.moveToTrash,
                    color: colors.danger,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (action == null) return;
    if (!context.mounted) return;
    switch (action) {
      case 'open':
        await open(context, document, onChanged: onChanged);
        break;
      case 'copy':
        await copyText(context, document);
        break;
      case 'txt':
        await exportDocument(context, document, DocumentTextFormat.txt);
        break;
      case 'doc':
        await exportDocument(context, document, DocumentTextFormat.doc);
        break;
      case 'pdf_text':
        await exportDocument(context, document, DocumentTextFormat.pdf);
        break;
      case 'pdf_images':
        await exportImagesPdf(context, document);
        break;
      case 'lock':
        await toggleLock(context, document, onChanged: onChanged);
        break;
      case 'save':
        await toggleSaved(context, document, onChanged: onChanged);
        break;
      case 'trash':
        await moveToTrash(context, document, onChanged: onChanged);
        break;
    }
  }
}
