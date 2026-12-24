import 'dart:async';

import 'package:flutter/material.dart';

/// Rotates the brand word the same way the splash title does: DocumentApp → OCR →
/// SCAN, with a soft cross-fade and scale between words.
class CyclingBrandWord extends StatefulWidget {
  final TextStyle? style;
  final Duration interval;
  final List<String> words;

  const CyclingBrandWord({
    super.key,
    this.style,
    this.interval = const Duration(seconds: 2),
    this.words = const <String>['DocumentApp', 'OCR', 'SCAN'],
  });

  @override
  State<CyclingBrandWord> createState() => _CyclingBrandWordState();
}

class _CyclingBrandWordState extends State<CyclingBrandWord> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.interval, (_) {
      if (!mounted) return;
      setState(() => _index = (_index + 1) % widget.words.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      transitionBuilder: (child, animation) {
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
            child: child,
          ),
        );
      },
      child: Text(
        widget.words[_index],
        key: ValueKey<int>(_index),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: widget.style,
      ),
    );
  }
}
