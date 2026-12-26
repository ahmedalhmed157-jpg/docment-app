import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/platform/app_file.dart';
import '../../../../core/settings/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';

/// Account/profile page (kept separate from Settings).
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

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
          const SizedBox(height: 18),
          SurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, color: colors.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.settingsMovedHint,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 12.5,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
