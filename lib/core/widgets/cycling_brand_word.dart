import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Rotates the brand word between DocumentApp and SCAN with a left-to-right
/// wipe: the outgoing word is wiped away as the incoming word is revealed.
class CyclingBrandWord extends StatefulWidget {
  final TextStyle? style;
  final Duration interval;
  final List<String> words;

  const CyclingBrandWord({
    super.key,
    this.style,
    this.interval = const Duration(seconds: 2),
    this.words = const <String>['DocumentApp', 'SCAN'],
  });

  @override
  State<CyclingBrandWord> createState() => _CyclingBrandWordState();
}

class _CyclingBrandWordState extends State<CyclingBrandWord>
    with SingleTickerProviderStateMixin {
  Timer? _timer;
  late final AnimationController _controller;
  int _index = 0;
  int _previousIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _timer = Timer.periodic(widget.interval, (_) => _advance());
  }

  void _advance() {
    if (!mounted || widget.words.length < 2) return;
    setState(() {
      _previousIndex = _index;
      _index = (_index + 1) % widget.words.length;
    });
    _controller
      ..stop()
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // [Text] merges its style with the inherited [DefaultTextStyle] (which
    // carries the app font family), so the measurement used to size the wipe
    // box has to merge the same way or the word gets clipped/ellipsized.
    final inheritedStyle = DefaultTextStyle.of(context).style;
    final effectiveStyle = inheritedStyle.merge(
      widget.style ??
          Theme.of(context).textTheme.titleMedium ??
          const TextStyle(),
    );
    final textScaler = MediaQuery.textScalerOf(context);
    final maxWidth = _maxWordWidth(widget.words, effectiveStyle, textScaler);
    final height = (effectiveStyle.fontSize ?? 16) * 1.6;

    Widget word(String text, Color accent) {
      final base = effectiveStyle;
      final InlineSpan span;
      if (text.length > 3 && text.endsWith('App')) {
        // Brand lock-up: "Document" in the text colour, "App" in emerald.
        span = TextSpan(
          children: [
            TextSpan(text: text.substring(0, text.length - 3), style: base),
            TextSpan(
              text: 'App',
              style: base.copyWith(color: accent),
            ),
          ],
        );
      } else if (text == 'SCAN') {
        span = TextSpan(
          text: text,
          style: base.copyWith(color: accent),
        );
      } else {
        span = TextSpan(text: text, style: base);
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: Text.rich(
          span,
          textDirection: TextDirection.ltr,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final progress = Curves.easeInOutCubic.transform(_controller.value);
        final isWiping = progress > 0 && progress < 1;
        final colors = context.colors;

        return SizedBox(
          width: maxWidth,
          height: height,
          child: Stack(
            children: [
              if (isWiping) ...[
                ClipRect(
                  clipper: _WipeClipper(progress: progress, incoming: false),
                  child: word(widget.words[_previousIndex], colors.primary),
                ),
                ClipRect(
                  clipper: _WipeClipper(progress: progress, incoming: true),
                  child: word(widget.words[_index], colors.primary),
                ),
                Positioned(
                  left: progress * maxWidth - 1.5,
                  top: height * 0.15,
                  bottom: height * 0.15,
                  width: 3,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
              ] else
                word(widget.words[_index], colors.primary),
            ],
          ),
        );
      },
    );
  }

  static double _maxWordWidth(
    List<String> words,
    TextStyle style,
    TextScaler textScaler,
  ) {
    var max = 0.0;
    for (final text in words) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        textScaler: textScaler,
      )..layout();
      max = math.max(max, painter.width);
      painter.dispose();
    }
    // A hair of slack keeps rounding between measurement and layout from
    // triggering an ellipsis on the longest word.
    return max + 2;
  }
}

class _WipeClipper extends CustomClipper<Rect> {
  final double progress;
  final bool incoming;

  const _WipeClipper({required this.progress, required this.incoming});

  @override
  Rect getClip(Size size) {
    final edge = progress * size.width;
    return incoming
        ? Rect.fromLTWH(0, 0, edge, size.height)
        : Rect.fromLTWH(edge, 0, size.width - edge, size.height);
  }

  @override
  bool shouldReclip(covariant _WipeClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.incoming != incoming;
}
