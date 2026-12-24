import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/di/injection_container.dart';
import 'core/localization/app_strings.dart';
import 'core/notifications/app_notification_service.dart';
import 'core/settings/app_settings_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/glass.dart';
import 'features/ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import 'features/onboarding/presentation/pages/name_setup_page.dart';
import 'features/shell/presentation/main_shell.dart';
import 'splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppNotificationService.instance.init();
  final settings = AppSettingsController();
  await settings.load();

  runApp(
    MyApp(
      settings: settings,
      viewModel: InjectionContainer.createOcrViewModel(),
    ),
  );
}

class MyApp extends StatefulWidget {
  final OcrViewModel? viewModel;
  final AppSettingsController? settings;

  const MyApp({super.key, this.viewModel, this.settings});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final AppSettingsController _settings;
  late final OcrViewModel _ocrViewModel;
  late final bool _ownsViewModel;

  @override
  void initState() {
    super.initState();
    _settings = widget.settings ?? AppSettingsController();
    _ownsViewModel = widget.viewModel == null;
    _ocrViewModel = widget.viewModel ?? InjectionContainer.createOcrViewModel();

    if (widget.settings == null && !_settings.isLoaded) {
      _settings.load();
    }
  }

  @override
  void dispose() {
    if (_ownsViewModel) _ocrViewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSettingsScope(
      controller: _settings,
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: AppStrings(_settings.isArabic).appName,
            locale: _settings.locale,
            supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
            localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _settings.themeMode,
            builder: (context, child) {
              return GlassBackground(
                child: Directionality(
                  textDirection: _settings.isArabic
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
            home: !_settings.isLoaded
                ? const _StartupLoadingScreen()
                : SplashScreen(
                    nextPage: _settings.hasUserName
                        ? MainShell(viewModel: _ocrViewModel)
                        : NameSetupPage(
                            nextPage: MainShell(viewModel: _ocrViewModel),
                          ),
                  ),
          );
        },
      ),
    );
  }
}

class _StartupLoadingScreen extends StatelessWidget {
  const _StartupLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(child: CircularProgressIndicator(color: AppTheme.primary)),
    );
  }
}
