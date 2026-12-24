import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../smart_document_data.dart';

/// Shows document-level intelligence and, crucially, which fields the model
/// was unsure about. It never claims a numeric OCR accuracy because JSON mode
/// does not expose token-level confidence.
class SmartReviewCard extends StatelessWidget {
  final SmartDocumentData data;

  const SmartReviewCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    if (data.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final strings = context.strings;
    final warning = data.hasUncertainFields ? colors.warning : colors.secondary;

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      color: warning.withValues(alpha: 0.05),
      border: Border.all(color: warning.withValues(alpha: 0.2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GradientIcon(
                icon: Icons.auto_awesome_rounded,
                size: 36,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  data.hasUncertainFields
                      ? strings.reviewNeeded
                      : strings.summaryTitle,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              PillBadge(
                label: data.hasUncertainFields
                    ? strings.uncertainFieldsTitle
                    : strings.done,
                color: warning,
                icon: data.hasUncertainFields
                    ? Icons.visibility_outlined
                    : Icons.check_circle_outline,
              ),
            ],
          ),
          if (data.summary != null) ...[
            const SizedBox(height: 10),
            Text(
              data.summary!,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
          if (data.store != null || data.purchaseDate != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (data.store != null)
                  PillBadge(
                    label: '${strings.storeLabel}: ${data.store}',
                    color: colors.primary,
                    icon: Icons.storefront_outlined,
                  ),
                if (data.purchaseDate != null)
                  PillBadge(
                    label:
                        '${strings.purchaseDateLabel}: ${formatDate(data.purchaseDate!)}',
                    color: colors.secondary,
                    icon: Icons.event_outlined,
                  ),
              ],
            ),
          ],
          if (data.dates.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              strings.reminderTitle,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final date in data.dates)
                  PillBadge(
                    label: date.label.isEmpty
                        ? formatDate(date.date)
                        : '${date.label} · ${formatDate(date.date)}',
                    color: colors.warning,
                    icon: Icons.event_available_outlined,
                  ),
              ],
            ),
          ],
          if (data.hasUncertainFields) ...[
            const SizedBox(height: 10),
            Text(
              strings.uncertainFieldsHint,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final field in data.uncertainFields)
                  PillBadge(label: field, color: colors.warning),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            strings.confidenceNote,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 10,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
