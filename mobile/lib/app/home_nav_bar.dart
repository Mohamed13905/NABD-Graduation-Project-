import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/contracts/enums.dart';
import '../core/l10n/generated/app_localizations.dart';
import '../core/session/session_manager.dart';
import '../core/theme/app_theme.dart';

enum HomeTab { home, visits, reviews, queue, chats, account }

/// The floating bar on the main pages. Patients also get the AI chat in its middle. Only the open page shows its name.
class HomeNavBar extends StatelessWidget {
  const HomeNavBar(this.current, {super.key});

  final HomeTab current;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final isDoctor = context.read<SessionManager>().user.value?.role == UserRole.doctor;
    final home = isDoctor ? '/doctor' : '/patient';
    Widget item(HomeTab tab, IconData icon, String label, String path) => Expanded(
      child: _Item(icon: icon, label: label, isCurrent: tab == current, onTap: () => context.go(path)),
    );
    // Labels keep a size that fits five items on a small phone.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 6, 16, 12),
        child: Material(
          color: context.colors.surfaceContainerHigh,
          elevation: 8,
          shadowColor: Colors.black38,
          shape: StadiumBorder(side: BorderSide(color: context.colors.outline.withValues(alpha: 0.5))),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: SizedBox(
              height: 68,
              child: Row(
                children: [
                  item(HomeTab.home, Icons.home_rounded, l10n.navHome, home),
                  if (isDoctor) ...[
                    item(HomeTab.queue, Icons.groups_outlined, l10n.navQueue, '$home/queue'),
                    item(HomeTab.reviews, Icons.fact_check_outlined, l10n.navReviews, '$home/reviews'),
                  ] else ...[
                    item(HomeTab.visits, Icons.calendar_month_outlined, l10n.navVisits, '$home/appointments'),
                    const _AiButton(),
                  ],
                  item(HomeTab.chats, Icons.chat_bubble_outline, l10n.navChats, '$home/messages'),
                  item(HomeTab.account, Icons.account_circle_outlined, l10n.navAccount, '$home/account'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.icon, required this.label, required this.isCurrent, required this.onTap});

  final IconData icon;
  final String label;
  final bool isCurrent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isCurrent ? context.nabd.accent : context.nabd.muted;
    return Semantics(
      button: true,
      selected: isCurrent,
      child: Tooltip(
        message: label,
        excludeFromSemantics: isCurrent,
        child: InkResponse(
          onTap: isCurrent ? null : onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 26),
              if (isCurrent)
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelSmall!.copyWith(color: color),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiButton extends StatelessWidget {
  const _AiButton();

  @override
  Widget build(BuildContext context) => Tooltip(
    message: L10n.of(context).triageTitle,
    child: Semantics(
      button: true,
      child: Material(
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(gradient: context.brandGradient),
          child: InkWell(
            onTap: () => context.go('/patient/triage'),
            child: SizedBox.square(dimension: 52, child: Icon(Icons.auto_awesome_outlined, color: context.colors.onPrimary)),
          ),
        ),
      ),
    ),
  );
}
