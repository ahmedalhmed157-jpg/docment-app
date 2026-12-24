// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;

import 'app_file.dart';

String _mimeFor(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.pdf')) return 'application/pdf';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return 'image/jpeg';
  }
  if (lower.endsWith('.txt') || lower.endsWith('.csv')) return 'text/plain';
  if (lower.endsWith('.doc')) return 'application/msword';
  return 'application/octet-stream';
}

Future<bool> openStoredFile(String path, {String? name}) async {
  try {
    final bytes = await readAppFileBytes(path);
    final fileName = (name == null || name.isEmpty) ? appFileName(path) : name;
    final url = html.Url.createObjectUrlFromBlob(
      html.Blob(<dynamic>[bytes], _mimeFor(fileName)),
    );

    final anchor = html.AnchorElement(href: url)
      ..download = fileName
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();

    // Keep the object URL alive long enough for the browser to start the
    // download, then release it.
    Future<void>.delayed(const Duration(seconds: 30), () {
      html.Url.revokeObjectUrl(url);
    });
    return true;
  } catch (_) {
    return false;
  }
}
