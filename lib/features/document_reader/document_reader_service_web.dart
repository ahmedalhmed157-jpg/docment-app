import 'dart:math';

import 'package:file_picker/file_picker.dart';

import '../../core/platform/app_file.dart';

class DocumentReaderService {
  const DocumentReaderService();

  Future<String?> pickDocument() async {
    final files = await FilePicker.pickFiles(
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

    if (files.isEmpty) return null;
    final file = files.first;

    final bytes = await file.readAsBytes();
    final name = file.name.isNotEmpty ? file.name : 'document.pdf';
    final extension = _extensionOf(name);
    final suffix =
        DateTime.now().microsecondsSinceEpoch.toString() +
        Random.secure().nextInt(1 << 30).toRadixString(36);
    final path = 'webreader://$suffix.$extension';
    final stored = await makeAppFile(path: path, name: name, bytes: bytes);
    return stored.path;
  }

  String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot >= name.length - 1) return 'pdf';
    return name.substring(dot + 1).toLowerCase();
  }
}
