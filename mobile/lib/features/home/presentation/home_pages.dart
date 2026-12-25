import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/home_nav_bar.dart';
import '../../../app/preference_actions.dart';
import '../../../core/contracts/article_dtos.dart';
import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/session_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/outbox/outbox.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/live_value.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/nabd_logo.dart';
import '../../articles/data/article_repository.dart';
import '../../articles/presentation/article_widgets.dart';
import '../../booking/data/booking_repository.dart';
import '../../clinic/clinic_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../clinic/presentation/care_areas.dart';
import '../../clinic/presentation/doctors_page.dart';
import '../../messages/presentation/messages_card.dart';
import '../../notifications/presentation/notification_bell.dart';
import '../../physio/presentation/physio_entry.dart';
import '../../queue/presentation/doctor_queue.dart';
import '../../queue/presentation/my_queue.dart';
import '../../review/presentation/reviews_card.dart';
import 'account_page.dart';

/// The frame of every signed-in home: a greeting with the clinic's logo, then the page's own parts.
class _HomeShell extends StatelessWidget {
  const _HomeShell({required this.children, this.lead, this.hasNavBar = true, this.isStrong = false});

  final List<Widget> Function(BuildContext context, UserDto user) children;
  final String? lead;

  /// Patients and doctors move between pages with the bar. Admins have a menu instead.
  final bool hasNavBar;

  /// Puts the greeting on the clinic's colour.
  final bool isStrong;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: hasNavBar ? const HomeNavBar(HomeTab.home) : null,
    body: SafeArea(
      bottom: false,
      child: ValueListenableBuilder(
        valueListenable: context.read<SessionManager>().user,
        builder: (context, user, _) {
          // Null for a moment after signing out, until the router leaves.
          if (user == null) return const SizedBox.shrink();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _Greeting(user: user, lead: lead, hasMenu: !hasNavBar, isStrong: isStrong),
              const SizedBox(height: 16),
              const _WaitingNote(),
              ...children(context, user),
            ],
          );
        },
      ),
    ),
  );
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.user, required this.lead, required this.hasMenu, required this.isStrong});

  final UserDto user;
  final String? lead;
  final bool hasMenu;
  final bool isStrong;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = user.name.of(l10n.localeName);
    final color = isStrong ? context.colors.onPrimary : context.colors.onSurface;
    final row = Row(
      children: [
        UserAvatar(name),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.hello(name), style: context.text.titleLarge!.copyWith(color: color)),
              if (lead case final lead?) Text(lead, style: context.text.bodyMedium!.copyWith(color: isStrong ? color : context.nabd.muted)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (hasMenu)
          const AccountMenu()
        else
          NotificationBell(path: user.role == UserRole.doctor ? '/doctor/notifications' : '/patient/notifications', color: color),
      ],
    );
    if (!isStrong) return row;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: context.brandGradient, borderRadius: BorderRadius.circular(24)),
      child: row,
    );
  }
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

/// A section's name, with a link to all of it.
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {this.path});

  final String title;
  final String? path;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(title, style: context.text.titleLarge)),
        if (path case final path?) TextButton(onPressed: () => context.go(path), child: Text(L10n.of(context).seeMore)),
      ],
    ),
  );
}

typedef _PatientData = ({List<AppointmentDto> visits, Catalogue catalogue});

class PatientHomePage extends StatelessWidget {
  const PatientHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final booking = context.read<BookingRepository>();
    final catalogue = context.read<CatalogueRepository>();
    return _HomeShell(
      lead: l10n.patientHomeLead,
      children: (context, _) => [
        const QuickAccess(),
        const SizedBox(height: 12),
        const _SearchButton(),
        const SizedBox(height: 16),
        const MyTicketCard(),
        const _AiCard(),
        const SizedBox(height: 12),
        const MessagesCard(),
        _LinkCard(icon: Icons.folder_shared_outlined, title: l10n.recordsTitle, text: l10n.recordsCard, path: '/patient/records'),
        LoadView<_PatientData>(
          isInline: true,
          refresh: booking.changes,
          load: () async {
            final [visits as List<AppointmentDto>, offer as Catalogue] = await Future.wait<Object>([
              booking.mine(),
              loadBookable(catalogue),
            ]);
            return (visits: visits, catalogue: offer);
          },
          builder: (context, data, _) => _PatientSections(data),
        ),
      ],
    );
  }
}

/// Looks like a search field, and opens the page that has one.
class _SearchButton extends StatelessWidget {
  const _SearchButton();

  @override
  Widget build(BuildContext context) => Material(
    color: context.colors.surfaceContainerHigh,
    shape: StadiumBorder(side: BorderSide(color: context.colors.outline)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => context.go('/patient/doctors'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          spacing: 12,
          children: [
            Icon(Icons.search, color: context.nabd.accent),
            Expanded(
              child: Text(L10n.of(context).searchDoctors, style: context.text.bodyLarge!.copyWith(color: context.nabd.muted)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _AiCard extends StatelessWidget {
  const _AiCard();

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final color = context.colors.onPrimary;
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(gradient: context.brandGradient),
        child: InkWell(
          onTap: () => context.go('/patient/triage'),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              spacing: 16,
              children: [
                NabdLogo(size: 52, color: color),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.triageTitle, style: context.text.titleLarge!.copyWith(color: color)),
                      const SizedBox(height: 2),
                      Text(l10n.triageCard, style: context.text.bodyMedium!.copyWith(color: color)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: color),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PatientSections extends StatelessWidget {
  const _PatientSections(this.data);

  final _PatientData data;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final now = DateTime.now();
    final next = [...data.visits.where((a) => a.status == AppointmentStatus.confirmed && a.startsAt.isAfter(now))]
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    final (:specialties, :doctors) = data.catalogue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SectionTitle(l10n.yourSchedule, path: '/patient/appointments'),
                if (next.isEmpty) ...[Text(l10n.noUpcoming, style: TextStyle(color: context.nabd.muted)), const SizedBox(height: 4)],
                for (final visit in next.take(2)) _VisitRow(visit),
              ],
            ),
          ),
        ),
        _SectionTitle(l10n.categories),
        const CareGrid(),
        const SizedBox(height: 8),
        if (doctors.isNotEmpty) ...[
          _SectionTitle(l10n.ourDoctors, path: '/patient/doctors'),
          _Strip([for (final (i, d) in doctors.take(6).indexed) _DoctorCard(d, index: i, path: bookingPathOf(d, specialties))]),
        ],
        LiveValue<List<ArticleDto>>(
          load: context.read<ArticleRepository>().list,
          builder: (context, articles) => articles == null || articles.isEmpty
              ? const SizedBox.shrink()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _SectionTitle(l10n.articlesTitle, path: '/patient/articles'),
                    _Strip([
                      for (final a in articles.take(5)) ArticleCard(a, topic: topicOf(a.specialtyKey, specialties, l10n), width: 240),
                    ]),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _LinkCard(icon: Icons.location_on_outlined, title: l10n.branchesTitle, text: l10n.branchesCard, path: '/patient/branches'),
      ],
    );
  }
}

/// A row of cards to scroll sideways, as high as its highest card, whatever the text size.
class _Strip extends StatelessWidget {
  const _Strip(this.cards);

  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: cards),
    ),
  );
}

class _VisitRow extends StatelessWidget {
  const _VisitRow(this.visit);

  final AppointmentDto visit;

  @override
  Widget build(BuildContext context) {
    final language = L10n.of(context).localeName;
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    final name = visit.doctorName.of(language);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        spacing: 12,
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: context.colors.primaryContainer,
            foregroundColor: context.colors.onPrimaryContainer,
            child: const Icon(Icons.person),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: context.text.titleMedium),
                Text(
                  joinFacts([clock.day(visit.startsAt, language), clock.time(visit.startsAt)]),
                  style: context.text.bodyMedium!.copyWith(color: context.nabd.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard(this.doctor, {required this.index, required this.path});

  final DoctorDto doctor;
  final int index;
  final String path;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final (from, to) = index.isEven
        ? (context.colors.secondary, context.colors.primary)
        : (context.colors.primary, const Color(0xFF333333));
    return SizedBox(
      width: 210,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 104,
              decoration: BoxDecoration(gradient: LinearGradient(colors: [from, to])),
              child: const Icon(Icons.person, size: 64, color: Colors.white),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(
                children: [
                  Text(doctor.name.of(language), textAlign: TextAlign.center, style: context.text.titleMedium),
                  Text(
                    doctor.title.of(language),
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium!.copyWith(color: context.nabd.accent),
                  ),
                  Text(
                    doctorFacts(doctor, l10n),
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(onPressed: () => context.go(path), child: Text(l10n.book)),
            ),
          ],
        ),
      ),
    );
  }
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
    lead: L10n.of(context).doctorHomeLead,
    isStrong: true,
    children: (context, user) {
      final l10n = L10n.of(context);
      return [
        FutureBuilder(
          future: _specialties,
          builder: (context, snapshot) {
            final own = [...?snapshot.data?.where((s) => user.specialtyKeys.contains(s.key))];
            if (own.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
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
        const QueueCard(),
        const ReviewsCard(),
        const MessagesCard(),
        if (user.canUsePhysicalTherapy) const TherapistCard(),
        _LinkCard(icon: Icons.contacts_outlined, title: l10n.patientsTitle, text: l10n.patientsCard, path: '/doctor/patients'),
        _LinkCard(icon: Icons.article_outlined, title: l10n.myArticles, text: l10n.myArticlesCard, path: '/doctor/articles'),
        _LinkCard(icon: Icons.bar_chart, title: l10n.myFigures, text: l10n.myFiguresCard, path: '/doctor/analytics'),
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
      hasNavBar: false,
      isStrong: true,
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
