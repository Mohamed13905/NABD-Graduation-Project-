import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/links.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/load_view.dart';
import '../data/catalogue_repository.dart';
import '../data/clinic_hours.dart';

typedef _Branches = ({List<BranchDto> branches, List<DoctorDto> doctors});

/// Where the clinic is, when its doctors work there, and how to reach it.
class BranchesPage extends StatelessWidget {
  const BranchesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.branchesTitle)),
      body: SafeArea(
        child: LoadView<_Branches>(
          load: () async {
            final [branches as List<BranchDto>, doctors as List<DoctorDto>] = await Future.wait<Object>([
              catalogue.branches(),
              catalogue.doctors(),
            ]);
            return (branches: branches, doctors: doctors);
          },
          builder: (context, data, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (data.branches.isEmpty) Text(l10n.noBranches, style: TextStyle(color: context.nabd.muted)),
                for (final b in data.branches) _BranchCard(b, hours: weeklyHours(data.doctors, b.id)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard(this.branch, {required this.hours});

  final BranchDto branch;
  final List<DayHours> hours;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final language = l10n.localeName;
    final muted = TextStyle(color: context.nabd.muted);
    // 1 January 2024 was a Monday.
    String day(int weekday) => DateFormat('EEEE', language).format(DateTime.utc(2024, 1, weekday));
    String time(int minutes) => '${'${minutes ~/ 60}'.padLeft(2, '0')}:${'${minutes % 60}'.padLeft(2, '0')}';
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              spacing: 12,
              children: [
                CircleAvatar(
                  backgroundColor: context.colors.primaryContainer,
                  foregroundColor: context.colors.onPrimaryContainer,
                  child: const Icon(Icons.location_on_outlined),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(branch.name.of(language), style: context.text.titleLarge),
                      Text(branch.address.of(language), style: muted),
                    ],
                  ),
                ),
              ],
            ),
            if (!branch.isActive)
              Text(l10n.branchUnavailable, style: TextStyle(color: context.colors.error))
            else if (hours.isNotEmpty) ...[
              Text(l10n.doctorHours, style: context.text.labelLarge),
              for (final h in hours)
                Text.rich(
                  TextSpan(
                    text: '${h.weekdays.map(day).join(language == 'ar' ? '، ' : ', ')}: ',
                    style: muted,
                    children: [
                      TextSpan(
                        text: h.times.map((t) => '${time(t.$1)} – ${time(t.$2)}').join(language == 'ar' ? '، ' : ', '),
                        style: context.text.bodyMedium,
                      ),
                    ],
                  ),
                ),
            ],
            Text('\u2066${branch.phone}\u2069', style: context.text.titleMedium),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (icon, label, action) in [
                  (Icons.phone_outlined, l10n.callBranch, () => dial(branch.phone)),
                  (Icons.chat_outlined, 'WhatsApp', () => openLink(context, whatsAppLink(branch.phone, l10n.whatsAppHello))),
                  (
                    Icons.directions_outlined,
                    l10n.directions,
                    () => openLink(context, mapLink('${branch.name.of(language)}, ${branch.address.of(language)}')),
                  ),
                ])
                  ActionChip(
                    avatar: Icon(icon, size: 18, color: context.nabd.accent),
                    label: Text(label),
                    onPressed: action,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
