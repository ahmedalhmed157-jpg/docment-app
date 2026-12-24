import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/platform/app_file.dart';
import '../../../../core/platform/open_file.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';

class DocumentReaderPage extends StatefulWidget {
  const DocumentReaderPage({super.key, required this.filePath});

  final String filePath;

  @override
  State<DocumentReaderPage> createState() => _DocumentReaderPageState();
}

class _DocumentReaderPageState extends State<DocumentReaderPage> {
  late final String _fileName;
  Uint8List? _bytes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _fileName = appFileName(widget.filePath);
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await readAppFileBytes(widget.filePath);
      if (!mounted) return;
      setState(() => _bytes = bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'missing');
    }
  }

  bool get _isImage {
    final lower = _fileName.toLowerCase();
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.webp');
  }

  Future<void> _open() async {
    final opened = await openStoredFile(widget.filePath, name: _fileName);
    if (!mounted) return;
    if (!opened) {
      AppSnack.show(context, context.strings.openFailed, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(_fileName, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: colors.border),
                  ),
                  child: _bytes == null
                      ? Center(
                          child: _error != null
                              ? Icon(
                                  Icons.description_outlined,
                                  size: 64,
                                  color: colors.secondary,
                                )
                              : CircularProgressIndicator(
                                  color: colors.primary,
                                ),
                        )
                      : _isImage
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(22),
                          child: AppImage(
                            bytes: _bytes,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.broken_image_outlined,
                              size: 56,
                              color: colors.secondary,
                            ),
                          ),
                        )
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.description_outlined,
                                size: 68,
                                color: colors.secondary,
                              ),
                              const SizedBox(height: 14),
                              Text(
                                formatFileSize(_bytes!.length),
                                style: TextStyle(color: colors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                strings.openDocumentHint,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _bytes == null ? null : _open,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(strings.openWithAnotherApp),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
