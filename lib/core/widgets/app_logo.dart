import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// The brand mark: a dark rounded tile with a white document inside gradient
/// scan brackets, matching the reference app icon.
class AppLogo extends StatelessWidget {
  final double size;

  const AppLogo({super.key, this.size = 90});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(size * 0.26);
    final stroke = (size * 0.055).clamp(2.0, 6.0);
    final bracket = size * 0.2;
    final inset = size * 0.13;

    Widget corner(Alignment alignment) {
      final top =
          alignment == Alignment.topLeft || alignment == Alignment.topRight;
      final bottom =
          alignment == Alignment.bottomLeft ||
          alignment == Alignment.bottomRight;
      final left =
          alignment == Alignment.topLeft || alignment == Alignment.bottomLeft;
      final right =
          alignment == Alignment.topRight || alignment == Alignment.bottomRight;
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
                right: right,
                color:
                    alignment == Alignment.topLeft ||
                        alignment == Alignment.bottomRight
                    ? colors.primary
                    : colors.secondary,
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
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A1550), Color(0xFF1B0F3A)],
        ),
        boxShadow: [
          BoxShadow(
            color: colors.primary.withValues(alpha: 0.30),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.08),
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
              size: size * 0.4,
              color: Colors.white,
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
      path.moveTo(0, size.height);
      path.lineTo(0, 0);
      path.lineTo(size.width, 0);
    } else if (top && right) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (bottom && left) {
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else if (bottom && right) {
      path.moveTo(0, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width, 0);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CornerPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.stroke != stroke;
}
