import 'dart:math';

import 'package:image_picker/image_picker.dart';

import '../../core/platform/app_file.dart';
import 'scan_input_source.dart';

/// Web document scan: the browser cannot run ML Kit's native document scanner,
/// so both actions use the image picker. The rest of the app only sees opaque
/// path strings, exactly like the native scanner.
class DocumentScanService {
  const DocumentScanService();

  Future<List<String>> scan(ScanInputSource source) async {
    final picker = ImagePicker();

    if (source == ScanInputSource.camera) {
      try {
        final image = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 95,
          maxWidth: 3000,
        );
        if (image == null) return const <String>[];
        return <String>[await _persist(image)];
      } catch (_) {
        // Most desktop browsers have no camera input; fall back to the gallery.
      }
    }

    final images = await picker.pickMultiImage(
      imageQuality: 95,
      maxWidth: 3000,
    );
    final paths = <String>[];
    for (final image in images) {
      paths.add(await _persist(image));
    }
    return paths;
  }

  Future<String> _persist(XFile image) async {
    final bytes = await image.readAsBytes();
    final name = image.name.isNotEmpty ? image.name : 'scan.jpg';
    final suffix =
        DateTime.now().microsecondsSinceEpoch.toString() +
        Random.secure().nextInt(1 << 30).toRadixString(36);
    final path = 'webscan://$suffix.$_extensionOf(name)';
    final stored = await makeAppFile(path: path, name: name, bytes: bytes);
    return stored.path;
  }

  String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot >= name.length - 1) return 'jpg';
    return name.substring(dot + 1).toLowerCase();
  }
}
