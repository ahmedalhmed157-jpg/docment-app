import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:offline_document_viewer/offline_document_viewer.dart';
import 'package:open_filex/open_filex.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';

class DocumentReaderPage extends StatelessWidget {
  const DocumentReaderPage({super.key, required this.filePath});

  final String filePath;

  Future<void> _openExternally(BuildContext context) async {
    final strings = context.strings;
    try {
      final result = await OpenFilex.open(filePath);
      if (!context.mounted) return;
      if (result.type != ResultType.done) {
        AppSnack.show(context, strings.openFailed, error: true);
      }
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.openFailed, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final fileName = filePath.split(Platform.pathSeparator).last;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: _supportsEmbeddedViewer
          ? DocumentView(
              source: DocumentSource.file(filePath),
              placeholderBuilder: (_) => Center(
                child: CircularProgressIndicator(color: colors.primary),
              ),
              errorBuilder: (context, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        size: 56,
                        color: colors.secondary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.viewerUnavailable,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _openExternally(context),
                        icon: const Icon(Icons.open_in_new),
                        label: Text(strings.openWithAnotherApp),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.description_outlined,
                      size: 64,
                      color: colors.secondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      strings.openDocumentHint,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => OpenFilex.open(filePath),
                      icon: const Icon(Icons.open_in_new),
                      label: Text(strings.open),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  /// The bundled viewer currently targets Android, iOS, macOS and Windows.
  /// Use the system's default viewer on Linux instead.
  bool get _supportsEmbeddedViewer =>
      !kIsWeb && defaultTargetPlatform != TargetPlatform.linux;
}
