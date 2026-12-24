// Avatar persistence facade: native file vs browser storage.
export 'avatar_store_io.dart' if (dart.library.html) 'avatar_store_web.dart';
