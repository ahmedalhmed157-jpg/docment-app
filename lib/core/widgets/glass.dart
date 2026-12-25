import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A simple page background. Glass-like surfaces use static translucency and
/// fine borders so rendering stays smooth on low-end devices.
class GlassBackground extends StatelessWidget {
  final Widget child;

  const GlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? <Color>[
                  colors.background,
                  const Color(0xFF1A0F3B),
                  colors.background,
                ]
              : <Color>[
                  const Color(0xFFFDFAFF),
                  colors.background,
                  const Color(0xFFEFE4FE),
                ],
        ),
      ),
      child: child,
    );
  }
}

/// A lightweight surface card with a clean border and soft tint.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Gradient? gradient;
  final Color? color;
  final Border? border;
  final VoidCallback? onTap;
  final double radius;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.gradient,
    this.color,
    this.border,
    this.onTap,
    this.radius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radiusValue = BorderRadius.circular(radius);
    final baseColor =
        color ??
        (gradient == null
            ? (isDark ? colors.surfaceElevated : colors.surface)
            : null);
    final surface = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: baseColor,
        gradient: gradient,
        borderRadius: radiusValue,
        border:
            border ??
            Border.all(
              color: colors.border.withValues(alpha: isDark ? 0.95 : 1),
              width: 1,
            ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.04),
            blurRadius: isDark ? 18 : 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    final content = onTap == null
        ? surface
        : Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: radiusValue,
              child: surface,
            ),
          );

    return margin == null ? content : Padding(padding: margin!, child: content);
  }
}

/// A regular app bar that follows the active theme.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? title;
  final Widget? leading;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final bool centerTitle;
  final PreferredSizeWidget? bottom;

  const GlassAppBar({
    super.key,
    this.title,
    this.leading,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.centerTitle = true,
    this.bottom,
  });

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: title,
      leading: leading,
      actions: actions,
      automaticallyImplyLeading: automaticallyImplyLeading,
      centerTitle: centerTitle,
      backgroundColor: context.colors.background,
      foregroundColor: context.colors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      bottom: bottom,
    );
  }
}

/// A solid dialog frame. Its child provides the dialog content.
class GlassDialogFrame extends StatelessWidget {
  final Widget child;

  const GlassDialogFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: context.colors.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ClipRRect(borderRadius: BorderRadius.circular(24), child: child),
    );
  }
}

/// A solid bottom sheet frame.
class GlassSheetFrame extends StatelessWidget {
  final Widget child;

  const GlassSheetFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surfaceElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: context.colors.border)),
      ),
      child: child,
    );
  }
}

/// A dialog with a standard title / content / actions layout.
class GlassDialog extends StatelessWidget {
  final Widget? title;
  final Widget? content;
  final List<Widget> actions;

  const GlassDialog({
    super.key,
    this.title,
    this.content,
    this.actions = const <Widget>[],
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return GlassDialogFrame(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              DefaultTextStyle.merge(
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
                child: title!,
              ),
            if (content != null) ...[
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: DefaultTextStyle.merge(
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 14,
                      height: 1.55,
                    ),
                    child: content!,
                  ),
                ),
              ),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 14),
              OverflowBar(
                alignment: MainAxisAlignment.end,
                overflowAlignment: OverflowBarAlignment.end,
                spacing: 8,
                children: actions,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<T?> showGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: builder,
  );
}

Future<T?> showGlassModalBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    backgroundColor: context.colors.surfaceElevated,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    builder: (context) => GlassSheetFrame(child: builder(context)),
  );
}
