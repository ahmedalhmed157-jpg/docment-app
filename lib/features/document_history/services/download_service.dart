// Downloads facade: filesystem native, browser storage on web.
export 'download_entry.dart';
export 'download_service_io.dart'
    if (dart.library.html) 'download_service_web.dart';
