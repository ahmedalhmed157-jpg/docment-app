class DownloadEntry {
  final String path;
  final String name;
  final String extension;
  final int size;
  final DateTime modifiedAt;

  const DownloadEntry({
    required this.path,
    required this.name,
    required this.extension,
    required this.size,
    required this.modifiedAt,
  });

  bool get isPdf => extension.toLowerCase() == 'pdf';

  bool get isImage {
    final value = extension.toLowerCase();
    return value == 'jpg' || value == 'jpeg' || value == 'png';
  }
}
