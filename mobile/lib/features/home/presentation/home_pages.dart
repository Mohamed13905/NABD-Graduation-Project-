import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/preference_actions.dart';
import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/outbox/outbox.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/forms.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../clinic/presentation/clinic_brand.dart';
import '../../messages/presentation/messages_card.dart';
import '../../physio/presentation/physio_entry.dart';
import '../../review/presentation/reviews_card.dart';

/// The frame of every signed-in home: the clinic, one account menu and a greeting.
class _HomeShell extends StatelessWidget {
  const _HomeShell({required this.children});

  final List<Widget> Function(BuildContext context, UserDto user) children;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const ClinicBrand(), actions: const [AccountMenu()]),
    body: SafeArea(
      child: ValueListenableBuilder(
        valueListenable: context.read<SessionManager>().user,
        builder: (context, user, _) {
          // Null for a moment after signing out, until the router leaves.
          if (user == null) return const SizedBox.shrink();
          final l10n = L10n.of(context);
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(l10n.hello(user.name.of(l10n.localeName)), style: context.text.headlineSmall),
              const SizedBox(height: 12),
              const _WaitingNote(),
              ...children(context, user),
            ],
          );
        },
      ),
    ),
  );
}

/// Messages that wait for the connection.
class _WaitingNote extends StatelessWidget {
  const _WaitingNote();

  @override
  Widget build(BuildContext context) {
    final outbox = context.read<Outbox>();
    return ListenableBuilder(
      listenable: outbox.changes,
      builder: (context, _) => switch (outbox.messages.length) {
        0 => const SizedBox.shrink(),
        final count => Padding(padding: const EdgeInsets.only(bottom: 12), child: Note(L10n.of(context).messagesWaiting(count))),
      },
    );
  }
}

/// A card that opens a page.
class _LinkCard extends StatelessWidget {
  const _LinkCard({required this.icon, required this.title, required this.text, required this.path});

  final IconData icon;
  final String title;
  final String text;
  final String path;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      onTap: () => context.go(path),
      leading: Icon(icon, color: context.nabd.accent),
      title: Text(title),
      subtitle: Text(text),
      trailing: Icon(Icons.chevron_right, color: context.nabd.accent),
    ),
  );
}

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key});

  @override
  Widget build(BuildContext context) => _HomeShell(
    children: (context, _) {
      final l10n = L10n.of(context);
      return [
        _LinkCard(icon: Icons.auto_awesome_outlined, title: l10n.triageTitle, text: l10n.triageCard, path: '/patient/triage'),
        _LinkCard(
          icon: Icons.calendar_month_outlined,
          title: l10n.appointmentsTitle,
          text: l10n.appointmentsCard,
          path: '/patient/appointments',
        ),
        const MessagesCard(),
      ];
    },
  );
}

class DoctorHomePage extends StatefulWidget {
  const DoctorHomePage({super.key});

  @override
  State<DoctorHomePage> createState() => _DoctorHomePageState();
}

class _DoctorHomePageState extends State<DoctorHomePage> {
  /// Only for the names. Without them the section is left out.
  late final Future<List<SpecialtyDto>> _specialties = context.read<CatalogueRepository>().specialties().onError((_, _) => const []);

  @override
  Widget build(BuildContext context) => _HomeShell(
    children: (context, user) {
      final l10n = L10n.of(context);
      return [
        const ReviewsCard(),
        const MessagesCard(),
        if (user.canUsePhysicalTherapy) const TherapistCard(),
        _LinkCard(icon: Icons.bar_chart, title: l10n.myFigures, text: l10n.myFiguresCard, path: '/doctor/analytics'),
        FutureBuilder(
          future: _specialties,
          builder: (context, snapshot) {
            final own = [...?snapshot.data?.where((s) => user.specialtyKeys.contains(s.key))];
            if (own.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.yourSpecialties, style: context.text.titleMedium),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [for (final s in own) Chip(label: Text(s.name.of(l10n.localeName)))]),
                ],
              ),
            );
          },
        ),
      ];
    },
  );
}

/// For admins. Here they only read the clinic's figures: their tools are on the website.
class StaffPage extends StatelessWidget {
  const StaffPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return _HomeShell(
      children: (context, _) => [
        Text(l10n.staffTitle, style: context.text.titleMedium),
        const SizedBox(height: 4),
        Text(l10n.staffBody),
        const SizedBox(height: 16),
        _LinkCard(icon: Icons.bar_chart, title: l10n.clinicFigures, text: l10n.clinicFiguresCard, path: '/staff/analytics'),
      ],
    );
  }
}
