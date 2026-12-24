import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/widgets.dart';

class AppImage extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final image = bytes != null
        ? Image.memory(
            bytes!,
            width: width,
            height: height,
            cacheWidth: cacheWidth,
            cacheHeight: cacheHeight,
            fit: fit,
            errorBuilder: errorBuilder,
          )
        : Image.file(
            File(path ?? ''),
            width: width,
            height: height,
            cacheWidth: cacheWidth,
            cacheHeight: cacheHeight,
            fit: fit,
            errorBuilder: errorBuilder,
          );
    return image;
  }
}
