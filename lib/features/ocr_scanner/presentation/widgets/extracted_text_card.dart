import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';

class ExtractedTextCard extends StatelessWidget {
  final String text;
  final bool isError;
  final String? title;
  final bool dense;

  static final RegExp _firstLetterRegex = RegExp(
    r'[A-Za-z\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );
  static final RegExp _arabicCharRegex = RegExp(
    r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF\uFB50-\uFDFF\uFE70-\uFEFF]',
  );

  const ExtractedTextCard({
    super.key,
    required this.text,
    this.isError = false,
    this.title,
    this.dense = false,
  });

  static TextDirection detectLineDirection(String line) {
    final match = _firstLetterRegex.firstMatch(line);
    if (match != null) {
      final firstLetter = match.group(0)!;
      if (_arabicCharRegex.hasMatch(firstLetter)) {
        return TextDirection.rtl;
      }
      return TextDirection.ltr;
    }
    return _arabicCharRegex.hasMatch(line)
        ? TextDirection.rtl
        : TextDirection.ltr;
  }

  void _copyText(BuildContext context) {
    if (text.isEmpty) return;
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(context.strings.copiedText)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    final errorColor = colors.danger;
    final errorBackground = colors.danger.withValues(alpha: 0.09);
    final errorBorder = colors.danger.withValues(alpha: 0.32);

    return Container(
      padding: EdgeInsets.all(dense ? 12 : 15),
      decoration: BoxDecoration(
        color: isError ? errorBackground : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isError ? errorBorder : colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.text_snippet_rounded,
                color: isError ? errorColor : colors.primary,
                size: dense ? 18 : 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title ?? (isError ? strings.error : strings.extractedText),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: dense ? 13.5 : 15,
                    color: isError ? errorColor : colors.primary,
                  ),
                ),
              ),
              if (!isError && text.isNotEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.copy_rounded,
                    color: colors.primary,
                    size: 19,
                  ),
                  onPressed: () => _copyText(context),
                  tooltip: strings.copyText,
                ),
            ],
          ),
          Divider(height: dense ? 14 : 20, color: colors.border),
          if (lines.isEmpty)
            Text(
              isError ? text : strings.exportEmptyText,
              style: TextStyle(
                fontSize: 13,
                color: isError ? errorColor : colors.textSecondary,
              ),
            )
          else
            SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in lines)
                    Builder(
                      builder: (context) {
                        final direction = isError
                            ? TextDirection.rtl
                            : detectLineDirection(line);
                        final isRtl = direction == TextDirection.rtl;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Directionality(
                            textDirection: direction,
                            child: Text(
                              line,
                              textDirection: direction,
                              textAlign: isRtl
                                  ? TextAlign.right
                                  : TextAlign.left,
                              style: TextStyle(
                                fontSize: dense ? 13.5 : 15,
                                height: 1.55,
                                color: isError
                                    ? errorColor
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
