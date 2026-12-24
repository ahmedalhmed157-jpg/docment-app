/// Small formatting helpers kept free of external packages so the app works
/// with both Arabic and English without adding `intl` as a dependency.
String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatDate(DateTime date) {
  final value = date.toLocal();
  return '${twoDigits(value.day)}/${twoDigits(value.month)}/${value.year}';
}

String formatDateTime(DateTime date) {
  final value = date.toLocal();
  return '${formatDate(value)} ${twoDigits(value.hour)}:${twoDigits(value.minute)}';
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Returns a filename-safe version of [value] (without an extension).
String sanitizeFileName(String value, {String fallback = 'document'}) {
  final cleaned = value
      .replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (cleaned.isEmpty) return fallback;
  return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
}
