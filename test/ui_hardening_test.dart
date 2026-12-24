import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/core/widgets/common.dart';
import 'package:ocr_app/features/document_history/data/document_history_service.dart';
import 'package:ocr_app/features/document_history/services/document_lock_service.dart';
import 'package:ocr_app/features/document_scan/presentation/pages/scan_result_page.dart';
import 'package:ocr_app/features/shell/presentation/widgets/floating_nav_bar.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;
}

Widget _app(Locale locale, Widget home) {
  return MaterialApp(
    locale: locale,
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: AppTheme.darkTheme,
    home: home,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('bottom navigation labels are localized in English', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: FloatingNavBar(index: 0, onSelected: (_) {}),
        ),
      ),
    );

    for (final label in ['Scan', 'Library', 'History', 'Account']) {
      expect(find.text(label), findsOneWidget, reason: 'Missing $label');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('bottom navigation stays within bounds at 2x text scale', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.darkTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child ?? const SizedBox.shrink(),
        ),
        home: Scaffold(
          body: const SizedBox.expand(),
          bottomNavigationBar: FloatingNavBar(index: 0, onSelected: (_) {}),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    for (final label in ['Scan', 'Library', 'History', 'Account']) {
      expect(find.text(label), findsOneWidget);
    }
  });

  testWidgets('error state shows the message and an actionable retry', (
    tester,
  ) async {
    var retried = false;
    await tester.pumpWidget(
      _app(
        const Locale('en'),
        Scaffold(
          body: AppErrorState(
            message: 'Could not load your data',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Could not load your data'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  group('locked document gating', () {
    late Directory root;
    const secret = 'secret receipt total 12345';

    setUp(() async {
      root = await Directory.systemTemp.createTemp('ocr_app_lock_ui_');
      PathProviderPlatform.instance = _FakePathProvider(root.path);
      const history = DocumentHistoryService();
      final saved = await history.saveDocument(
        id: 'locked-doc',
        title: 'Locked receipt',
        source: 'ocr',
        imagePaths: const <String>[],
        extractedTexts: const <String>[secret],
      );
      final hash = const DocumentLockService().generateHash('1234');
      await history.setLockCode(saved.id, hash);
      final loaded = await history.getDocument('locked-doc');
      expect(loaded, isNotNull);
      expect(loaded!.lockCodeHash, isNotNull);
    });

    tearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });

    testWidgets('locked document hides OCR text until unlocked', (
      tester,
    ) async {
      Future<void> pumpFrames() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 50));
        }
      }

      await tester.pumpWidget(
        _app(
          const Locale('en'),
          const ScanResultPage(
            imagePaths: <String>[],
            documentId: 'locked-doc',
            documentTitle: 'Locked receipt',
            initialExtractedTexts: <String>[secret],
            source: 'ocr',
          ),
        ),
      );
      // The result page loads the saved document from disk in initState. Let
      // that real I/O complete across a few cycles, then pump the loaded state.
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('Locked document').evaluate().isNotEmpty) break;
      }
      await pumpFrames();

      expect(find.textContaining(secret), findsNothing);
      expect(find.text('Locked document'), findsWidgets);
      expect(find.text('Unlock to view'), findsWidgets);

      await tester.tap(find.text('Unlock to view').first);
      await pumpFrames();
      expect(find.byType(TextField), findsOneWidget, reason: 'code dialog');
      await tester.enterText(find.byType(TextField).first, '1234');
      expect(find.text('OK'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await pumpFrames();

      expect(
        find.text('Unlock to view'),
        findsNothing,
        reason: 'unlock affordance should disappear after unlocking',
      );
      // The extracted text sits in a lazily built ListView child below the
      // summary card, so scroll it into view before checking its content.
      await tester.scrollUntilVisible(
        find.textContaining(secret),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await pumpFrames();
      expect(find.textContaining(secret), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
