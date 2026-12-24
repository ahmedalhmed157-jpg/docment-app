import 'package:open_filex/open_filex.dart';

Future<bool> openStoredFile(String path, {String? name}) async {
  final result = await OpenFilex.open(path);
  return result.type == ResultType.done;
}
