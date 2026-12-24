import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/error/failures.dart';
import 'package:ocr_app/features/document_history/data/document_history_service.dart';
import 'package:ocr_app/features/document_history/services/document_lock_service.dart';
import 'package:ocr_app/features/document_history/services/download_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory historyDirectory;
  late File primary;
  late File backup;
  late File temp;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr_app_hardening_test_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
    historyDirectory = Directory(
      '${root.path}${Platform.pathSeparator}ocr_app_history',
    );
    primary = File(
      '${historyDirectory.path}${Platform.pathSeparator}documents.json',
    );
    backup = File('${primary.path}.bak');
    temp = File('${primary.path}.tmp');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> seedTwoDocuments() async {
    const service = DocumentHistoryService();
    await service.saveDocument(
      id: 'doc-1',
      title: 'First',
      source: 'ocr',
      imagePaths: const <String>[],
      extractedTexts: const <String>['one'],
    );
    await service.saveDocument(
      id: 'doc-2',
      title: 'Second',
      source: 'ocr',
      imagePaths: const <String>[],
      extractedTexts: const <String>['two'],
    );
  }

  group('DocumentHistoryService storage', () {
    test(
      'writes atomically through a temp file and rotates the backup',
      () async {
        await seedTwoDocuments();

        expect(await primary.exists(), isTrue);
        expect(await backup.exists(), isTrue);
        expect(await temp.exists(), isFalse);

        final documents = await const DocumentHistoryService().getDocuments();
        expect(documents, hasLength(2));
        expect(
          documents.map((document) => document.id),
          containsAll(<String>['doc-1', 'doc-2']),
        );
      },
    );

    test('recovers from the backup when the primary JSON is corrupt', () async {
      await seedTwoDocuments();
      await primary.writeAsString('{ this is not json');

      final documents = await const DocumentHistoryService().getDocuments();

      expect(documents, hasLength(1));
      expect(documents.single.id, 'doc-1');
      expect(await primary.readAsString(), contains('doc-1'));
      expect(await backup.exists(), isTrue);
      expect(await temp.exists(), isFalse);
    });

    test('recovers from the backup when the primary file is missing', () async {
      await seedTwoDocuments();
      expect(await backup.exists(), isTrue);
      await primary.delete();

      // An interrupted atomic write can leave no primary but a valid backup.
      // That must not look like a fresh, empty install.
      final documents = await const DocumentHistoryService().getDocuments();

      expect(documents, hasLength(1));
      expect(documents.single.id, 'doc-1');
      expect(await primary.exists(), isTrue);
    });

    test(
      'throws DocumentStorageFailure for malformed JSON without a backup',
      () async {
        await historyDirectory.create(recursive: true);
        await primary.writeAsString('"not a list"');

        await expectLater(
          const DocumentHistoryService().getDocuments(),
          throwsA(isA<DocumentStorageFailure>()),
        );
      },
    );

    test('a missing history file returns an empty list', () async {
      expect(await const DocumentHistoryService().getDocuments(), isEmpty);
    });

    test('setLockCode reports whether the document was updated', () async {
      const service = DocumentHistoryService();
      expect(await service.setLockCode('missing-id', 'hash'), isFalse);

      final document = await service.saveDocument(
        id: 'locked',
        title: 'Locked',
        source: 'ocr',
        imagePaths: const <String>[],
        extractedTexts: const <String>[],
      );
      expect(await service.setLockCode(document.id, 'hash'), isTrue);
      expect((await service.getDocument(document.id))!.lockCodeHash, 'hash');
      expect(await service.setLockCode(document.id, null), isTrue);
      expect((await service.getDocument(document.id))!.lockCodeHash, isNull);
    });
  });

  group('DocumentLockService', () {
    const service = DocumentLockService();

    test('generates and verifies PBKDF2 hashes with a random salt', () {
      final hash = service.generateHash('1234');
      final parts = hash.split(r'$');

      expect(parts, hasLength(4));
      expect(parts[0], 'pbkdf2');
      expect(parts[1], '100000');
      expect(base64.decode(parts[2]), hasLength(16));
      expect(service.verify('1234', hash), isTrue);
      expect(service.verify('4321', hash), isFalse);
      expect(service.generateHash('1234'), isNot(hash));
    });

    test('still verifies legacy sha256 hashes', () {
      final legacy = sha256
          .convert(utf8.encode('ocr_app_lock:1234'))
          .toString();

      expect(service.verify('1234', legacy), isTrue);
      expect(service.verify('9999', legacy), isFalse);
    });
  });

  group('DownloadService', () {
    test(
      'move/restore/delete return false for a missing source file',
      () async {
        const service = DownloadService();
        final missing = DownloadEntry(
          path: '${root.path}${Platform.pathSeparator}missing.pdf',
          name: 'missing.pdf',
          extension: 'pdf',
          size: 0,
          modifiedAt: DateTime.now(),
        );

        expect(await service.moveToTrash(missing), isFalse);
        expect(await service.restore(missing), isFalse);
        expect(await service.delete(missing), isFalse);
      },
    );

    test(
      'moveToTrash and restore return true after a successful move',
      () async {
        const service = DownloadService();
        final entry = await service.saveBytes(
          bytes: Uint8List.fromList(<int>[1, 2, 3]),
          fileName: 'report',
          extension: 'txt',
        );

        expect(await service.moveToTrash(entry), isTrue);
        final trashed = await service.trashed();
        expect(trashed, hasLength(1));
        expect(await service.restore(trashed.single), isTrue);
        expect(await service.list(), hasLength(1));
      },
    );
  });
}
