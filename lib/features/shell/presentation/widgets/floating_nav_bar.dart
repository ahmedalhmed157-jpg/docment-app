import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';

/// A detached bottom bar with four equal destinations. The scanner is the
/// first tab and the app's home page. It is the only surface that still uses a
/// restrained backdrop blur.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgTop = isDark ? const Color(0xFF3A2E6E) : const Color(0xFFFFE38A);
    final bgBottom = isDark ? const Color(0xFF2A2157) : const Color(0xFFFFC95C);
    final borderColor = isDark
        ? const Color(0xFF7A6BC0)
        : const Color(0xFFE3A93A);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Container(
          height: 72,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                blurRadius: 24,
                spreadRadius: -4,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      bgTop.withValues(alpha: 0.88),
                      bgBottom.withValues(alpha: 0.88),
                    ],
                  ),
                  border: Border.all(color: borderColor, width: 1.6),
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
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.18)
                : Colors.transparent,
            border: selected
                ? Border.all(
                    color: colors.primary.withValues(alpha: 0.45),
                    width: 1.2,
                  )
                : null,
            borderRadius: BorderRadius.circular(16),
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

/// Nav labels are kept on a single line inside a fixed-height bar. The size is
/// already computed from (and clamped against) the device text scaler, so the
/// label renders with scaling disabled to prevent Flutter applying the scaler a
/// second time and overflowing the bar at large accessibility sizes.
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
