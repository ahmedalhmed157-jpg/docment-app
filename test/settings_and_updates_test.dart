import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/core/settings/app_settings_controller.dart';
import 'package:ocr_app/core/theme/app_theme.dart';
import 'package:ocr_app/core/update/app_update_service.dart';
import 'package:ocr_app/features/account/presentation/pages/account_page.dart';
import 'package:ocr_app/features/settings/presentation/pages/settings_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _wrap(Widget child, AppSettingsController settings) {
  return AppSettingsScope(
    controller: settings,
    child: MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.darkTheme,
      builder: (context, widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: widget ?? const SizedBox.shrink(),
      ),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('Account and Settings are separate pages', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'settings.user_name': 'أحمد',
    });
    final settings = AppSettingsController();
    await settings.load();

    await tester.pumpWidget(_wrap(const AccountPage(), settings));
    await tester.pumpAndSettle();

    expect(find.text('الحساب'), findsWidgets);
    expect(find.text('الإعدادات'), findsNothing);
    // App download lives on the web header only, not in the app itself.
    expect(find.text('تحميل التطبيق'), findsNothing);
    expect(find.text('التحقق من التحديثات'), findsNothing);

    await tester.pumpWidget(_wrap(const SettingsPage(), settings));
    await tester.pumpAndSettle();

    expect(find.text('الإعدادات'), findsWidgets);
    expect(find.text('اللغة'), findsOneWidget);
    expect(find.text('المظهر'), findsOneWidget);
    expect(find.text('تحميل التطبيق'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('التحقق من التحديثات'),
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('التحقق من التحديثات'), findsOneWidget);
  });

  test('AppUpdateInfo detects newer builds and versions', () {
    const current = AppUpdateInfo(
      currentVersion: '1.3.0',
      currentBuild: 17,
      latestVersion: '1.3.0',
      latestBuild: 17,
      downloadUrl: 'https://example.com/app-release.apk',
      notes: '',
      mandatory: false,
    );
    expect(current.hasUpdate, isFalse);

    const newerBuild = AppUpdateInfo(
      currentVersion: '1.3.0',
      currentBuild: 17,
      latestVersion: '1.3.0',
      latestBuild: 18,
      downloadUrl: 'https://example.com/app-release.apk',
      notes: '',
      mandatory: false,
    );
    expect(newerBuild.hasUpdate, isTrue);

    const newerVersion = AppUpdateInfo(
      currentVersion: '1.3.0',
      currentBuild: 17,
      latestVersion: '1.4.0',
      latestBuild: 17,
      downloadUrl: 'https://example.com/app-release.apk',
      notes: '',
      mandatory: false,
    );
    expect(newerVersion.hasUpdate, isTrue);
  });
}
