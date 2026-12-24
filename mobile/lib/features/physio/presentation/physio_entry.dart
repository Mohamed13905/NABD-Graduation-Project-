import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/count_card.dart';
import '../data/physio_repository.dart';

/// The title of these pages. It shrinks on a narrow phone instead of being cut off.
class PhysioTitle extends StatelessWidget {
  const PhysioTitle({super.key});

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, child: Text(L10n.of(context).physioTitle));
}

/// The patient's only way in, on My appointments. It shows nothing without a physical therapy booking.
class PhysioEntry extends StatelessWidget {
  const PhysioEntry({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: context.read<SessionManager>().user,
    builder: (context, user, _) {
      if (user == null || !user.canUsePhysicalTherapy) return const SizedBox.shrink();
      final l10n = L10n.of(context);
      return Card(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        color: context.colors.primaryContainer,
        child: ListTile(
          contentPadding: const EdgeInsets.all(16),
          textColor: context.colors.onPrimaryContainer,
          iconColor: context.colors.onPrimaryContainer,
          onTap: () => context.go('/patient/physio'),
          leading: const Icon(Icons.accessibility_new),
          title: Text(l10n.physioTitle),
          subtitle: Text(l10n.physioEntry),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    },
  );
}

/// On the home page of physical therapists only.
class TherapistCard extends StatelessWidget {
  const TherapistCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final physio = context.read<PhysioRepository>();
    return CountCard(
      icon: Icons.accessibility_new,
      title: l10n.physioTitle,
      path: '/doctor/physio',
      changes: physio.changes,
      count: () async => (await physio.sessions()).where((s) => s.confirmedAt == null).length,
      text: (count) => l10n.physioWaiting(count ?? 0),
    );
  }
}
