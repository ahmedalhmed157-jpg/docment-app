// Document picker facade: native path vs browser-stored bytes.
export 'document_reader_service_io.dart'
    if (dart.library.html) 'document_reader_service_web.dart';
