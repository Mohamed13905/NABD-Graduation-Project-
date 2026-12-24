import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/home_nav_bar.dart';
import '../../../app/preference_actions.dart';
import '../../../app/settings_cubit.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../clinic/clinic_cubit.dart';
import '../../clinic/presentation/clinic_brand.dart';

/// Who is signed in, the app's settings, and signing out. For patients and doctors.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final settings = context.watch<SettingsCubit>();
    final clinic = context.watch<ClinicCubit>().state;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navAccount)),
      bottomNavigationBar: const HomeNavBar(HomeTab.account),
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: context.read<SessionManager>().user,
          builder: (context, user, _) {
            // Null for a moment after signing out, until the router leaves.
            if (user == null) return const SizedBox.shrink();
            return SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  UserAvatar(user.name.of(l10n.localeName), radius: 36),
                  const SizedBox(height: 10),
                  Text(user.name.of(l10n.localeName), textAlign: TextAlign.center, style: context.text.titleLarge),
                  Text(
                    user.email,
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(color: context.nabd.muted),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user.role == UserRole.doctor ? l10n.doctor : l10n.patient,
                    style: context.text.labelLarge!.copyWith(color: context.nabd.accent),
                  ),
                  const SizedBox(height: 20),
                  if (user.role == UserRole.patient) ...[
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (final (icon, title, path) in [
                            (Icons.badge_outlined, l10n.profileTitle, '/patient/profile'),
                            (Icons.folder_shared_outlined, l10n.recordsTitle, '/patient/records'),
                            (Icons.health_and_safety_outlined, l10n.insuranceTitle, '/patient/insurance'),
                            (Icons.location_on_outlined, l10n.branchesTitle, '/patient/branches'),
                          ])
                            ListTile(
                              leading: Icon(icon),
                              title: Text(title),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.go(path),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        if (clinic != null)
                          ListTile(
                            leading: ClinicLogo(url: clinic.logoUrl, size: 28),
                            title: Text(clinic.name.of(l10n.localeName)),
                            subtitle: Text(l10n.myClinic),
                          ),
                        SwitchListTile(
                          secondary: const Icon(Icons.dark_mode_outlined),
                          title: Text(l10n.darkMode),
                          value: settings.state.isDark,
                          onChanged: (_) => settings.toggleTheme(),
                        ),
                        ListTile(leading: const Icon(Icons.translate), title: Text(l10n.switchLanguage), onTap: settings.toggleLanguage),
                        ListTile(
                          leading: const Icon(Icons.logout),
                          iconColor: context.colors.error,
                          textColor: context.colors.error,
                          title: Text(l10n.signOut),
                          onTap: () => signOut(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The first letter of a name, without a doctor's title.
String initialOf(String name) => name.trim().replaceFirst(RegExp(r'^(dr|د)\.\s*', caseSensitive: false), '').characters.take(1).string;

/// The first letter of a name in a circle. The server has no pictures of people.
class UserAvatar extends StatelessWidget {
  const UserAvatar(this.name, {super.key, this.radius = 26});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CircleAvatar(
      radius: radius,
      backgroundColor: context.colors.primaryContainer,
      child: Text(
        initialOf(name),
        textScaler: TextScaler.noScaling,
        style: context.text.titleLarge!.copyWith(fontSize: radius * 0.8, color: context.colors.onPrimaryContainer),
      ),
    ),
  );
}
