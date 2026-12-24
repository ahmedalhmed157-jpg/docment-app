// Platform-neutral file helpers.
// Native: AppFile is exactly dart:io File. Web: a bytes-backed wrapper.
export 'app_file_io.dart' if (dart.library.html) 'app_file_web.dart';
