import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ota_update/ota_update.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:android_intent_plus/android_intent.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/notifications/app_notification_service.dart';
import '../../../../core/update/app_update_service.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/platform/app_file.dart';
import '../../../../core/settings/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  static const String _version = AppConfig.appVersion;
  static const String _telegramHandle = '@AH1IQ';
  static const String _instagramHandle = '@a.h_md';

  Future<void> _applySetting(
    BuildContext context,
    Future<bool> Function() action,
  ) async {
    final updated = await action();
    if (!context.mounted) return;
    if (!updated) {
      AppSnack.show(context, context.strings.settingsSaveFailed, error: true);
    }
  }

  Future<void> _editName(
    BuildContext context,
    AppSettingsController settings,
  ) async {
    final strings = context.strings;
    var draftName = settings.userName;
    final result = await showGlassDialog<String>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: Text(strings.editName),
        content: TextFormField(
          initialValue: settings.userName,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            labelText: strings.displayName,
            prefixIcon: const Icon(Icons.person_outline_rounded),
          ),
          onChanged: (value) => draftName = value,
          onFieldSubmitted: (value) {
            if (value.trim().isNotEmpty) Navigator.pop(dialogContext, value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () {
              if (draftName.trim().isNotEmpty) {
                Navigator.pop(dialogContext, draftName);
              }
            },
            child: Text(strings.save),
          ),
        ],
      ),
    );
    if (result == null || !context.mounted) return;
    final updated = await settings.setUserName(result);
    if (context.mounted) {
      AppSnack.show(
        context,
        updated ? strings.nameUpdated : strings.settingsSaveFailed,
        error: !updated,
      );
    }
  }

  Future<void> _pickAvatar(
    BuildContext context,
    AppSettingsController settings,
    ImageSource source,
  ) async {
    final strings = context.strings;
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final image = await makeAppFile(
        path: picked.path,
        name: picked.name,
        bytes: bytes,
      );
      final persisted = await settings.persistAvatar(image);
      if (!context.mounted) return;
      if (persisted == null) {
        AppSnack.show(context, strings.imagePickFailed, error: true);
        return;
      }
      AppSnack.show(context, strings.photoUpdated);
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.imagePickFailed, error: true);
      }
    }
  }

  Future<void> _showAvatarOptions(
    BuildContext context,
    AppSettingsController settings,
  ) async {
    final strings = context.strings;
    final action = await showGlassModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final colors = sheetContext.colors;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(
                  Icons.photo_library_rounded,
                  color: colors.primary,
                ),
                title: Text(strings.fromGallery),
                onTap: () => Navigator.pop(sheetContext, 'gallery'),
              ),
              ListTile(
                leading: Icon(Icons.camera_alt_rounded, color: colors.primary),
                title: Text(strings.fromCamera),
                onTap: () => Navigator.pop(sheetContext, 'camera'),
              ),
              if (settings.avatarPath != null)
                ListTile(
                  leading: Icon(
                    Icons.person_off_outlined,
                    color: colors.secondary,
                  ),
                  title: Text(strings.removePhoto),
                  onTap: () => Navigator.pop(sheetContext, 'remove'),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (action == null || !context.mounted) return;
    if (action == 'remove') {
      final updated = await settings.removeAvatar();
      if (!context.mounted) return;
      AppSnack.show(
        context,
        updated ? strings.photoUpdated : strings.settingsSaveFailed,
        error: !updated,
      );
      return;
    }
    await _pickAvatar(
      context,
      settings,
      action == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
  }

  Future<void> _copyHandle(BuildContext context, String handle) async {
    await Clipboard.setData(ClipboardData(text: handle));
    if (context.mounted) {
      AppSnack.show(context, context.strings.copied);
    }
  }

  Future<void> _openDownloadPage(BuildContext context) async {
    final uri = Uri.tryParse(AppConfig.appDownloadUrl);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!context.mounted) return;
    if (!ok) {
      AppSnack.show(context, context.strings.loadFailed, error: true);
    }
  }

  Future<void> _openInstallUnknownAppsSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    final intent = AndroidIntent(
      action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
      data: 'package:${AppConfig.androidPackageName}',
    );
    await intent.launch();
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    final strings = context.strings;
    if (kIsWeb) {
      AppSnack.show(context, strings.webUpdatesHint);
      return;
    }

    AppSnack.show(context, strings.checkingUpdates);
    try {
      final info = await const AppUpdateService().check();
      if (!context.mounted) return;
      if (info == null) {
        AppSnack.show(context, strings.updateCheckFailed, error: true);
        return;
      }
      if (!info.hasUpdate) {
        AppSnack.show(context, strings.upToDate);
        return;
      }

      final dialogContext = context;
      final action = await showDialog<String>(
        context: dialogContext,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.updateAvailable),
          content: Text(
            [
              strings.updateAvailableBody(
                info.latestVersion,
                info.currentVersion,
              ),
              if (info.notes.trim().isNotEmpty) info.notes.trim(),
              strings.installUnknownAppsHint,
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'settings'),
              child: Text(strings.openInstallSettings),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'later'),
              child: Text(strings.later),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'update'),
              child: Text(strings.updateNow),
            ),
          ],
        ),
      );

      if (action == 'settings') {
        await _openInstallUnknownAppsSettings();
        return;
      }
      if (action != 'update' || !dialogContext.mounted) return;
      final url = info.downloadUrl;
      await _runOtaUpdate(dialogContext, url);
    } catch (_) {
      if (context.mounted) {
        AppSnack.show(context, strings.updateCheckFailed, error: true);
      }
    }
  }

  Future<void> _runOtaUpdate(BuildContext context, String url) async {
    final strings = context.strings;
    final progress = ValueNotifier<String>('0%');
    var dialogOpen = true;
    await AppNotificationService.instance.show(
      id: 3001,
      title: strings.appName,
      body: strings.updateDownloadingNotification,
    );
    if (!context.mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.updateAvailable),
        content: ValueListenableBuilder<String>(
          valueListenable: progress,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text(value),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _openInstallUnknownAppsSettings,
            child: Text(strings.openInstallSettings),
          ),
        ],
      ),
    ).whenComplete(() => dialogOpen = false);

    try {
      OtaUpdate()
          .execute(url, destinationFilename: 'docment-update.apk')
          .listen((event) async {
            final value = event.value;
            if (event.status == OtaStatus.DOWNLOADING) {
              progress.value = '${value ?? '0'}%';
            } else if (event.status == OtaStatus.INSTALLING) {
              progress.value = strings.updateDownloadedNotification;
              await AppNotificationService.instance.show(
                id: 3002,
                title: strings.appName,
                body: strings.updateDownloadedNotification,
              );
              if (dialogOpen && context.mounted) {
                Navigator.of(context, rootNavigator: true).maybePop();
              }
            } else if (event.status == OtaStatus.PERMISSION_NOT_GRANTED_ERROR) {
              if (dialogOpen && context.mounted) {
                Navigator.of(context, rootNavigator: true).maybePop();
              }
              if (context.mounted) {
                AppSnack.show(
                  context,
                  strings.installUnknownAppsHint,
                  error: true,
                );
              }
              await _openInstallUnknownAppsSettings();
            } else if (event.status == OtaStatus.ALREADY_RUNNING_ERROR ||
                event.status == OtaStatus.INTERNAL_ERROR ||
                event.status == OtaStatus.DOWNLOAD_ERROR ||
                event.status == OtaStatus.CHECKSUM_ERROR) {
              if (dialogOpen && context.mounted) {
                Navigator.of(context, rootNavigator: true).maybePop();
              }
              if (context.mounted) {
                AppSnack.show(context, strings.updateCheckFailed, error: true);
              }
            }
          });
    } catch (_) {
      if (dialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).maybePop();
      }
      if (context.mounted) {
        AppSnack.show(context, strings.updateCheckFailed, error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final settings = AppSettingsScope.of(context);
    final avatarPath = settings.avatarPath;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
        children: [
          AppPageHeader(
            title: strings.accountTitle,
            subtitle: strings.accountSubtitle,
            icon: Icons.person_rounded,
          ),
          const SizedBox(height: 18),
          SurfaceCard(
            padding: const EdgeInsets.all(16),
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                colors.secondary.withValues(alpha: 0.1),
                colors.primary.withValues(alpha: 0.05),
              ],
            ),
            border: Border.all(color: colors.secondary.withValues(alpha: 0.16)),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: colors.surfaceElevated,
                      child: avatarPath == null
                          ? Icon(
                              Icons.person_rounded,
                              size: 38,
                              color: colors.textSecondary,
                            )
                          : ClipOval(
                              child: AppImage(
                                path: avatarPath,
                                bytes: settings.avatarBytes,
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.person_rounded,
                                  size: 38,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      bottom: -2,
                      left: -2,
                      child: InkWell(
                        onTap: () => _showAvatarOptions(context, settings),
                        customBorder: const CircleBorder(),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: colors.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.background,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            Icons.photo_camera_rounded,
                            size: 15,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        settings.userName.isEmpty
                            ? strings.greetingFallback
                            : settings.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.tapToChange,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        children: [
                          Flexible(
                            child: OutlinedButton.icon(
                              onPressed: () => _editName(context, settings),
                              icon: const Icon(Icons.edit_rounded, size: 16),
                              label: Text(
                                strings.editName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 48),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: () =>
                                _showAvatarOptions(context, settings),
                            tooltip: strings.changePhoto,
                            visualDensity: VisualDensity.compact,
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints.tightFor(
                              width: 48,
                              height: 48,
                            ),
                            icon: Icon(
                              Icons.photo_library_outlined,
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(title: strings.language),
          const SizedBox(height: 9),
          SurfaceCard(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                Expanded(
                  child: _Choice(
                    label: strings.arabic,
                    icon: Icons.translate_rounded,
                    selected: settings.isArabic,
                    onTap: () =>
                        _applySetting(context, () => settings.setArabic(true)),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _Choice(
                    label: strings.english,
                    icon: Icons.language_rounded,
                    selected: !settings.isArabic,
                    onTap: () =>
                        _applySetting(context, () => settings.setArabic(false)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionHeader(title: strings.theme),
          const SizedBox(height: 9),
          SurfaceCard(
            padding: const EdgeInsets.all(6),
            child: Row(
              children: [
                Expanded(
                  child: _Choice(
                    label: strings.light,
                    icon: Icons.light_mode_rounded,
                    selected: !settings.isDark,
                    onTap: () => _applySetting(
                      context,
                      () => settings.setThemeMode(ThemeMode.light),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _Choice(
                    label: strings.dark,
                    icon: Icons.dark_mode_rounded,
                    selected: settings.isDark,
                    onTap: () => _applySetting(
                      context,
                      () => settings.setThemeMode(ThemeMode.dark),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(title: strings.contact),
          const SizedBox(height: 9),
          SurfaceCard(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                _ContactTile(
                  icon: Icons.send_rounded,
                  label: strings.telegram,
                  handle: _telegramHandle,
                  onTap: () => _copyHandle(context, _telegramHandle),
                ),
                Divider(height: 1, color: colors.border),
                _ContactTile(
                  icon: Icons.camera_alt_rounded,
                  label: strings.instagram,
                  handle: _instagramHandle,
                  onTap: () => _copyHandle(context, _instagramHandle),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              strings.contactHint,
              style: TextStyle(color: colors.textSecondary, fontSize: 10.5),
            ),
          ),
          const SizedBox(height: 22),
          SectionHeader(title: strings.about),
          const SizedBox(height: 9),
          SurfaceCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                const AppLogo(size: 62),
                const SizedBox(height: 12),
                Text(
                  strings.appName,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${strings.version} $_version',
                  style: TextStyle(color: colors.textSecondary, fontSize: 11.5),
                ),
                const SizedBox(height: 12),
                Text(
                  strings.aboutText,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 12,
                    height: 1.6,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _openDownloadPage(context),
                    icon: const Icon(Icons.download_rounded),
                    label: Text(strings.downloadApp),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _checkForUpdates(context),
                    icon: const Icon(Icons.system_update_alt_rounded),
                    label: Text(strings.checkUpdates),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.downloadAppHint,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.textSecondary, fontSize: 10.5),
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: colors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(
                      color: colors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Text(
                    strings.madeBy,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.primary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  '© ${DateTime.now().year} · ${strings.rights}',
                  style: TextStyle(color: colors.textSecondary, fontSize: 10.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected
                ? colors.primary.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? colors.primary.withValues(alpha: 0.5)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? colors.primary : colors.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected ? colors.primary : colors.textSecondary,
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String handle;
  final VoidCallback onTap;

  const _ContactTile({
    required this.icon,
    required this.label,
    required this.handle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: colors.primary, size: 20),
        ),
        title: Text(
          label,
          style: TextStyle(
            color: colors.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          handle,
          style: TextStyle(color: colors.textSecondary, fontSize: 11.5),
        ),
        trailing: Icon(
          Icons.copy_rounded,
          size: 18,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}
