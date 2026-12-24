import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/generated/app_localizations.dart';
import '../core/outbox/outbox.dart';
import '../core/session/session_manager.dart';
import 'settings_cubit.dart';

/// Signing out clears the phone, so it asks first when something was not sent.
Future<void> _signOut(BuildContext context) async {
  final session = context.read<SessionManager>();
  if (context.read<Outbox>().messages.isNotEmpty) {
    final isSure = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = L10n.of(context);
        return AlertDialog(
          title: Text(l10n.signOutUnsentTitle),
          content: Text(l10n.signOutUnsent),
          scrollable: true,
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.cancel)),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.signOut)),
          ],
        );
      },
    );
    if (isSure != true) return;
  }
  await session.signOut();
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: L10n.of(context).switchLanguage,
    onPressed: context.read<SettingsCubit>().toggleLanguage,
    icon: const Icon(Icons.translate),
  );
}

class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final isDark = context.watch<SettingsCubit>().state.isDark;
    return IconButton(
      tooltip: isDark ? l10n.useLightMode : l10n.useDarkMode,
      onPressed: context.read<SettingsCubit>().toggleTheme,
      icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}

/// Theme, language and sign-out behind one button, so the top bar keeps room for the clinic's name.
class AccountMenu extends StatelessWidget {
  const AccountMenu({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final settings = context.read<SettingsCubit>();
    final isDark = settings.state.isDark;
    PopupMenuItem<VoidCallback> item(IconData icon, String label, VoidCallback action) => PopupMenuItem(
      value: action,
      child: Row(
        children: [
          Icon(icon, size: 20),
          const SizedBox(width: 12),
          Flexible(child: Text(label)),
        ],
      ),
    );
    return PopupMenuButton<VoidCallback>(
      tooltip: l10n.menu,
      icon: const Icon(Icons.account_circle_outlined),
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        item(
          isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
          isDark ? l10n.useLightMode : l10n.useDarkMode,
          settings.toggleTheme,
        ),
        item(Icons.translate, l10n.switchLanguage, settings.toggleLanguage),
        item(Icons.logout, l10n.signOut, () => _signOut(context)),
      ],
    );
  }
}
