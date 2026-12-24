import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/settings/app_settings_controller.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/common.dart';

/// Shown once, before the main shell, so the user chooses the name used across
/// the app instead of receiving a hard-coded default.
class NameSetupPage extends StatefulWidget {
  final Widget nextPage;

  const NameSetupPage({super.key, required this.nextPage});

  @override
  State<NameSetupPage> createState() => _NameSetupPageState();
}

class _NameSetupPageState extends State<NameSetupPage> {
  String _name = '';
  String? _error;
  bool _saving = false;

  Future<void> _submit() async {
    if (_saving) return;
    final strings = context.strings;
    final name = _name.trim();
    if (name.isEmpty) {
      setState(() => _error = strings.nameRequired);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    final settings = AppSettingsScope.of(context);
    final saved = await settings.setUserName(name);
    if (!mounted) return;
    if (!saved) {
      setState(() {
        _saving = false;
        _error = strings.settingsSaveFailed;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    await Navigator.of(context).pushReplacement<void, void>(
      MaterialPageRoute<void>(builder: (_) => widget.nextPage),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: -90,
              right: -70,
              child: _Glow(
                color: colors.primary.withValues(alpha: 0.16),
                size: 240,
              ),
            ),
            Positioned(
              bottom: -100,
              left: -80,
              child: _Glow(
                color: colors.secondary.withValues(alpha: 0.14),
                size: 270,
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppLogo(size: 96),
                      const SizedBox(height: 20),
                      Text(
                        strings.welcomeNameTitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        strings.welcomeNameSubtitle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 12.5,
                          height: 1.6,
                        ),
                      ),
                      const SizedBox(height: 26),
                      SurfaceCard(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              autofocus: true,
                              textCapitalization: TextCapitalization.words,
                              textInputAction: TextInputAction.done,
                              onChanged: (value) {
                                _name = value;
                                if (_error != null) {
                                  setState(() => _error = null);
                                }
                              },
                              onFieldSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                labelText: strings.displayName,
                                hintText: strings.greetingFallback,
                                errorText: _error,
                                prefixIcon: const Icon(
                                  Icons.person_outline_rounded,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _saving ? null : _submit,
                              icon: _saving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.arrow_forward_rounded),
                              label: Text(
                                _saving
                                    ? strings.loading
                                    : strings.continueLabel,
                              ),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 50),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        strings.tagline,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;

  const _Glow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}
