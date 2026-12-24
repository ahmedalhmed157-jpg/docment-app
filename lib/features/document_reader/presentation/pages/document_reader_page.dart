// Reader facade: embedded native viewer vs browser open/download flow.
export 'document_reader_page_io.dart'
    if (dart.library.html) 'document_reader_page_web.dart';
