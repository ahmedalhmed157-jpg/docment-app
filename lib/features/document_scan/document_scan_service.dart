// Document scan facade: ML Kit on Android, browser picker on web.
export 'scan_input_source.dart';
export 'document_scan_service_io.dart'
    if (dart.library.html) 'document_scan_service_web.dart';
