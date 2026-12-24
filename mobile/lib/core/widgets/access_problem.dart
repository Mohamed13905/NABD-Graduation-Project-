import 'package:app_settings/app_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../error/api_failure.dart';
import '../l10n/generated/app_localizations.dart';
import 'forms.dart';

/// Why the camera or microphone does not work, and what to do about it. After "Don't allow" the phone may stop asking,
/// so the way to the app's settings is always offered next to trying again.
class AccessProblem extends StatelessWidget {
  const AccessProblem({super.key, required this.failure, required this.onRetry, this.message, this.onClose});

  final ApiFailure failure;

  /// Said instead of the failure's own message.
  final String? message;
  final VoidCallback onRetry;
  final VoidCallback? onClose;

  Future<void> _openSettings() async {
    try {
      await AppSettings.openAppSettings();
    } on PlatformException {
      // The message already says where to look.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        Note(message ?? failure.message(l10n), isError: true),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            if (onClose != null) TextButton(onPressed: onClose, child: Text(l10n.closeLabel)),
            if (!kIsWeb && (failure.code?.endsWith('.denied') ?? false))
              OutlinedButton.icon(onPressed: _openSettings, icon: const Icon(Icons.settings_outlined), label: Text(l10n.openSettings)),
            FilledButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      ],
    );
  }
}
