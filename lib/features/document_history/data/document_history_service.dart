// Document history facade: filesystem native, browser storage on web.
export 'document_history_service_io.dart'
    if (dart.library.html) 'document_history_service_web.dart';
