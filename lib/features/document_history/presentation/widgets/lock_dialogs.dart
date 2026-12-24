import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../data/saved_ocr_document.dart';
import '../../services/document_lock_service.dart';

/// Prompts for a numeric security code. Returns the entered code or null when
/// the user cancels.
Future<String?> showCodeDialog(
  BuildContext context, {
  required String title,
  String? message,
  bool confirm = false,
}) {
  return showGlassDialog<String>(
    context: context,
    builder: (_) =>
        _CodeDialog(title: title, message: message, confirm: confirm),
  );
}

/// Shows a six-or-more digit code entry dialog and verifies it against the
/// hash stored on the document.
Future<bool> verifyDocumentCode(
  BuildContext context,
  SavedOcrDocument document,
) async {
  if (!document.isLocked) return true;
  final strings = context.strings;
  final code = await showCodeDialog(
    context,
    title: strings.securityCode,
    message: strings.verifyCodeMessage,
  );
  if (code == null) return false;
  final valid = const DocumentLockService().verify(code, document.lockCodeHash);
  if (!valid && context.mounted) {
    AppSnack.show(context, strings.wrongCode, error: true);
  }
  return valid;
}

/// Same as [verifyDocumentCode] but uses a raw hash so callers that keep the
/// document in local state can re-use it.
Future<bool> verifyCodeHash(BuildContext context, String? storedHash) async {
  if (storedHash == null || storedHash.isEmpty) return true;
  final strings = context.strings;
  final code = await showCodeDialog(
    context,
    title: strings.securityCode,
    message: strings.verifyCodeMessage,
  );
  if (code == null) return false;
  final valid = const DocumentLockService().verify(code, storedHash);
  if (!valid && context.mounted) {
    AppSnack.show(context, strings.wrongCode, error: true);
  }
  return valid;
}

class _CodeDialog extends StatefulWidget {
  final String title;
  final String? message;
  final bool confirm;

  const _CodeDialog({required this.title, this.message, required this.confirm});

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final TextEditingController _code = TextEditingController();
  final TextEditingController _confirmation = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  void _submit() {
    final strings = context.strings;
    final service = const DocumentLockService();
    final code = _code.text.trim();
    if (!service.isValidCode(code)) {
      setState(() => _error = strings.codeTooShort);
      return;
    }
    if (widget.confirm && _confirmation.text.trim() != code) {
      setState(() => _error = strings.codeMismatch);
      return;
    }
    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final inputFormatters = <TextInputFormatter>[
      FilteringTextInputFormatter.digitsOnly,
      LengthLimitingTextInputFormatter(12),
    ];

    return GlassDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.message != null) ...[
              Text(
                widget.message!,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 14),
            ],
            TextField(
              controller: _code,
              autofocus: true,
              obscureText: _obscure,
              keyboardType: TextInputType.number,
              inputFormatters: inputFormatters,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, letterSpacing: 6),
              decoration: InputDecoration(
                labelText: strings.securityCode,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscure
                      ? strings.showPassword
                      : strings.hidePassword,
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (widget.confirm) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _confirmation,
                obscureText: _obscure,
                keyboardType: TextInputType.number,
                inputFormatters: inputFormatters,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, letterSpacing: 6),
                decoration: InputDecoration(
                  labelText: strings.confirmCode,
                  prefixIcon: const Icon(Icons.verified_user_outlined),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.danger,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(strings.cancel),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    child: Text(strings.ok),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
