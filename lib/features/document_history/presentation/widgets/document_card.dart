import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../data/saved_ocr_document.dart';

class DocumentCard extends StatelessWidget {
  final SavedOcrDocument document;
  final VoidCallback? onTap;
  final VoidCallback? onMenu;
  final Widget? trailing;

  const DocumentCard({
    super.key,
    required this.document,
    this.onTap,
    this.onMenu,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final sourceColor = document.isOcr ? colors.primary : colors.secondary;

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(11),
      onTap: onTap,
      child: Row(
        children: [
          _Thumbnail(document: document),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        document.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (document.isLocked)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: Semantics(
                          label: strings.documentLocked,
                          child: Icon(
                            Icons.lock_rounded,
                            size: 15,
                            color: colors.secondary,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    PillBadge(
                      label: document.isOcr
                          ? strings.ocrSource
                          : strings.scanSource,
                      color: sourceColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      strings.pagesCount(document.imagePaths.length),
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 12,
                      color: colors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      formatDateTime(document.updatedAt),
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else if (onMenu != null)
            IconButton(
              onPressed: onMenu,
              tooltip: strings.documentMenu,
              icon: Icon(Icons.more_vert_rounded, color: colors.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  final SavedOcrDocument document;

  const _Thumbnail({required this.document});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final fallback = Container(
      width: 58,
      height: 66,
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Icon(
        document.isOcr
            ? Icons.text_snippet_rounded
            : Icons.document_scanner_rounded,
        color: document.isOcr ? colors.primary : colors.secondary,
        size: 25,
      ),
    );

    if (document.imagePaths.isEmpty) return fallback;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AppImage(
        path: document.imagePaths.first,
        width: 58,
        height: 66,
        cacheWidth: 116,
        cacheHeight: 132,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
