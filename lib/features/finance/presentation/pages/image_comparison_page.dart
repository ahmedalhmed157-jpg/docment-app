import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';

class ImageComparisonPage extends StatefulWidget {
  const ImageComparisonPage({super.key});

  @override
  State<ImageComparisonPage> createState() => _ImageComparisonPageState();
}

class _ImageComparisonPageState extends State<ImageComparisonPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final documents = await _history.getDocuments();
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  bool _hasComparison(SavedOcrDocument document) {
    if (document.isDeleted || document.isLocked) return false;
    final sources = document.effectiveSourceImagePaths;
    final processed = document.imagePaths;
    if (processed.isEmpty || sources.isEmpty) return false;
    if (document.imageFilters?.isNotEmpty ?? false) return true;
    for (var index = 0; index < sources.length; index++) {
      if (index >= processed.length) return true;
      if (sources[index] != processed[index]) return true;
    }
    return false;
  }

  Future<void> _open(SavedOcrDocument document) async {
    await DocumentActions.open(context, document, onChanged: _load);
  }

  Widget _thumb(BuildContext context, String path, Color color) {
    return Expanded(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          height: 132,
          child: AppImage(
            path: path,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(
              color: color.withValues(alpha: 0.08),
              child: Icon(Icons.image_not_supported_outlined, color: color),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final entries = _documents.where(_hasComparison).toList(growable: false);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.compareImages),
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              AppPageHeader(
                title: strings.compareImages,
                subtitle: strings.compareImagesHint,
                icon: Icons.compare_arrows_rounded,
              ),
              const SizedBox(height: 14),
              if (_loading)
                const AppSkeletonList(count: 2)
              else if (_loadError)
                SurfaceCard(
                  child: AppErrorState(
                    message: strings.loadFailed,
                    onRetry: _load,
                  ),
                )
              else if (entries.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.compare_arrows_rounded,
                    title: strings.comparisonEmpty,
                    message: strings.compareImagesHint,
                    compact: true,
                  ),
                )
              else
                for (final document in entries)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          document.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            _thumb(
                              context,
                              document.effectiveSourceImagePaths.first,
                              colors.primary,
                            ),
                            const SizedBox(width: 10),
                            _thumb(
                              context,
                              document.imagePaths.first,
                              colors.success,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                strings.originalImage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                strings.processedImage,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => _open(document),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: Text(strings.openDocument),
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              InfoBanner(
                icon: Icons.lock_outline_rounded,
                text: strings.localOnlyHint,
                color: colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
