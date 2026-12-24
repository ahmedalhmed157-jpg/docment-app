import 'package:file_picker/file_picker.dart';

class DocumentReaderService {
  const DocumentReaderService();

  Future<String?> pickDocument() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'ppt',
        'pptx',
        'xls',
        'xlsx',
        'rtf',
        'csv',
      ],
    );

    final path = file?.path;
    if (path == null || path.trim().isEmpty) {
      return null;
    }
    return path;
  }
}
