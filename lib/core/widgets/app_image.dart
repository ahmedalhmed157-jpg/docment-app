// Path-based image widget: Image.file on native, Image.memory on web.
export 'app_image_io.dart' if (dart.library.html) 'app_image_web.dart';
