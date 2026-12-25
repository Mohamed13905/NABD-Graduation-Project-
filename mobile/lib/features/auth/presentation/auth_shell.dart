import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/preference_actions.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/nabd_logo.dart';
import '../../clinic/clinic_cubit.dart';
import '../../clinic/presentation/clinic_brand.dart';

/// The frame of every screen before signing in: the clinic in its own colours, a title and one form.
class AuthShell extends StatelessWidget {
  const AuthShell({super.key, required this.title, required this.lead, required this.child, this.icon = Icons.monitor_heart_outlined});

  final String title;
  final String lead;
  final Widget child;

  /// Drawn large and faint behind the title.
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final onBrand = context.colors.onPrimary;
    return AnnotatedRegion(
      value: onBrand.computeLuminance() > 0.5 ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Header(title: title, lead: lead, icon: icon),
              SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 488),
                    child: Padding(padding: const EdgeInsets.fromLTRB(24, 28, 24, 24), child: child),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.lead, required this.icon});

  final String title;
  final String lead;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final onBrand = context.colors.onPrimary;
    final clinic = context.watch<ClinicCubit>().state;
    final l10n = L10n.of(context);
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: context.brandGradient),
        child: Stack(
          children: [
            PositionedDirectional(
              end: -36,
              bottom: -36,
              child: ExcludeSemantics(child: Icon(icon, size: 200, color: onBrand.withValues(alpha: 0.1))),
            ),
            SafeArea(
              bottom: false,
              child: IconTheme(
                data: IconThemeData(color: onBrand),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (Navigator.of(context).canPop()) BackButton(color: onBrand),
                          const Spacer(),
                          const LanguageButton(),
                          const ThemeButton(),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (clinic?.logoUrl case final url?) ClinicLogo(url: url, size: 44) else NabdLogo(size: 44, color: onBrand),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    clinic?.name.of(l10n.localeName) ?? l10n.appName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: context.text.titleLarge!.copyWith(color: onBrand),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 24),
                            Text(title, style: context.text.headlineMedium!.copyWith(color: onBrand)),
                            const SizedBox(height: 6),
                            Text(lead, style: context.text.bodyLarge!.copyWith(color: onBrand)),
                          ],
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
      Text(
        question,
        textAlign: TextAlign.center,
        style: context.text.bodyMedium!.copyWith(color: context.nabd.muted),
      ),
      TextButton(onPressed: onPressed, child: Text(action)),
    ],
  );
}
