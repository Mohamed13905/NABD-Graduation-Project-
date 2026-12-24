import 'package:material_ui/material_ui.dart';

import '../../../app/preference_actions.dart';
import '../../../core/theme/app_theme.dart';
import '../../clinic/presentation/clinic_brand.dart';

/// The frame of every screen before signing in: the clinic, a title and one form.
class AuthShell extends StatelessWidget {
  const AuthShell({super.key, required this.title, required this.lead, required this.child});

  final String title;
  final String lead;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const ClinicBrand(), actions: const [LanguageButton(), ThemeButton()]),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(title, style: context.text.headlineSmall),
                const SizedBox(height: 6),
                Text(lead, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A question and a link, such as "Don't have an account? Create account". It wraps on narrow screens.
class AuthLink extends StatelessWidget {
  const AuthLink({super.key, required this.question, required this.action, required this.onPressed});

  final String question;
  final String action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(question, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
      TextButton(onPressed: onPressed, child: Text(action)),
    ],
  );
}
