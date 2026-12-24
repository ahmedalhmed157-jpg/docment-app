import 'dart:io';
import 'dart:typed_data';

/// Native platforms already have durable filesystem paths, so no wrapper is
/// needed. The typedef keeps every pre-existing `File` call site source-
/// compatible while the shared code only relies on the helpers below.
typedef AppFile = File;

Future<AppFile> makeAppFile({
  required String path,
  required String name,
  Uint8List? bytes,
}) async => File(path);

AppFile appFileFromPath(String path) => File(path);

Future<Uint8List> readAppFileBytes(String path) => File(path).readAsBytes();

Future<bool> appFileExists(String path) => File(path).exists();

String appFileName(String path) => path.split(Platform.pathSeparator).last;

/// Writes filtered/exported bytes back to a native file path.
Future<void> storeAppFileBytes(
  String path,
  Uint8List bytes, {
  String? name,
}) async {
  await File(path).writeAsBytes(bytes, flush: true);
}

Future<void> deleteAppFile(String path) async {}
