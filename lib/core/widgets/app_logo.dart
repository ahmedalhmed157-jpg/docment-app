import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The brand mark: a document framed by emerald scan brackets, matching the
/// reference app icon (white glyph on dark, dark glyph on light).
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 90});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final stroke = (size * 0.055).clamp(2.0, 7.0);
    final bracket = size * 0.24;
    final inset = size * 0.06;
    final glyphColor = isDark ? Colors.white : colors.textPrimary;

    Widget corner(Alignment alignment) {
      final top =
          alignment == Alignment.topLeft || alignment == Alignment.topRight;
      final bottom =
          alignment == Alignment.bottomLeft ||
          alignment == Alignment.bottomRight;
      final left =
          alignment == Alignment.topLeft || alignment == Alignment.bottomLeft;
      return Align(
        alignment: alignment,
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: SizedBox(
            width: bracket,
            height: bracket,
            child: CustomPaint(
              painter: _CornerPainter(
                top: top,
                bottom: bottom,
                left: left,
                right: !left,
                color: colors.primary,
                stroke: stroke,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: isDark ? 0.22 : 0.16),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: Stack(
        children: [
          corner(Alignment.topLeft),
          corner(Alignment.topRight),
          corner(Alignment.bottomLeft),
          corner(Alignment.bottomRight),
          Center(
            child: Icon(
              Icons.description_rounded,
              size: size * 0.44,
              color: glyphColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  final bool top;
  final bool bottom;
  final bool left;
  final bool right;
  final Color color;
  final double stroke;

  const _CornerPainter({
    required this.top,
    required this.bottom,
    required this.left,
    required this.right,
    required this.color,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    final path = Path();
    if (top && left) {
      path
        ..moveTo(0, size.height)
        ..lineTo(0, 0)
        ..lineTo(size.width, 0);
    } else if (top && right) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height);
    } else if (bottom && left) {
      path
        ..moveTo(0, 0)
        ..lineTo(0, size.height)
        ..lineTo(size.width, size.height);
    } else if (bottom && right) {
      path
        ..moveTo(0, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width, 0);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.stroke != stroke;
}
