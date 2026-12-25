import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';

/// A compact, low-cost navigation surface. The glass effect comes from a
/// lightly tinted surface and a fine border instead of backdrop filtering.
class FloatingNavBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelected;

  const FloatingNavBar({
    super.key,
    required this.index,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Container(
          height: 70,
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.border, width: 1),
          ),
          child: Row(
            children: [
              Expanded(
                child: _NavItem(
                  icon: Icons.document_scanner_rounded,
                  label: strings.scan,
                  selected: index == 0,
                  onTap: () => onSelected(0),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.collections_bookmark_rounded,
                  label: strings.library,
                  selected: index == 1,
                  onTap: () => onSelected(1),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.history_rounded,
                  label: strings.history,
                  selected: index == 2,
                  onTap: () => onSelected(2),
                ),
              ),
              Expanded(
                child: _NavItem(
                  icon: Icons.person_rounded,
                  label: strings.account,
                  selected: index == 3,
                  onTap: () => onSelected(3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = selected ? colors.primary : colors.textSecondary;
    final labelSize = MediaQuery.textScalerOf(context)
        .scale(9)
        .clamp(9.0, 12.0);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.13)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
            border: selected
                ? Border.all(
                    color: colors.primary.withValues(alpha: 0.24),
                    width: 1,
                  )
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: tone),
              const SizedBox(height: 2),
              _NavLabel(
                label: label,
                size: labelSize,
                color: tone,
                weight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keep labels on one line while respecting accessibility text scaling.
class _NavLabel extends StatelessWidget {
  final String label;
  final double size;
  final Color color;
  final FontWeight weight;

  const _NavLabel({
    required this.label,
    required this.size,
    required this.color,
    required this.weight,
  });

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: color, fontSize: size, fontWeight: weight),
      ),
    );
  }
}
