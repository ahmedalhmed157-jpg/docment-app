import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../platform/app_file.dart';

class AppImage extends StatefulWidget {
  const AppImage({
    super.key,
    this.path,
    this.bytes,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.fit,
    this.errorBuilder,
  });

  final String? path;
  final Uint8List? bytes;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final BoxFit? fit;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  State<AppImage> createState() => _AppImageState();
}

class _AppImageState extends State<AppImage> {
  Future<Uint8List>? _future;

  @override
  void initState() {
    super.initState();
    _future = _resolve();
  }

  @override
  void didUpdateWidget(covariant AppImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.path != widget.path || oldWidget.bytes != widget.bytes) {
      _future = _resolve();
    }
  }

  Future<Uint8List> _resolve() {
    final bytes = widget.bytes;
    if (bytes != null) return Future<Uint8List>.value(bytes);
    final path = widget.path;
    if (path == null || path.isEmpty) {
      return Future<Uint8List>.error(StateError('No image path supplied.'));
    }
    return readAppFileBytes(path);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return Image.memory(
            snapshot.data!,
            width: widget.width,
            height: widget.height,
            cacheWidth: widget.cacheWidth,
            cacheHeight: widget.cacheHeight,
            fit: widget.fit,
            errorBuilder: widget.errorBuilder,
          );
        }
        if (snapshot.hasError && widget.errorBuilder != null) {
          return widget.errorBuilder!(
            context,
            snapshot.error ?? Object(),
            snapshot.stackTrace,
          );
        }
        return SizedBox(width: widget.width, height: widget.height);
      },
    );
  }
}
