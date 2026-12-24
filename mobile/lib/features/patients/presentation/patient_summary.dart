import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/auto_text.dart';
import '../../clinic/clinic_cubit.dart';
import '../../home/presentation/account_page.dart';

/// Full years between two calendar days.
int ageOn(DateTime day, DateTime birth) =>
    day.year - birth.year - (day.month < birth.month || (day.month == birth.month && day.day < birth.day) ? 1 : 0);

/// Who the patient is, with what a doctor must know before prescribing.
class PatientSummary extends StatelessWidget {
  const PatientSummary(this.patient, {super.key});

  final ProfileDto patient;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final p = patient;
    final name = p.name.of(l10n.localeName);
    final today = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '').toClinic(DateTime.now());
    final warnings = [
      for (final (label, names) in [(l10n.allergies, p.allergies), (l10n.chronicConditions, p.chronic)])
        if (names.isNotEmpty) (label, names),
    ];
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              spacing: 12,
              children: [
                UserAvatar(name, radius: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: context.text.titleLarge),
                      Text(
                        joinFacts([
                          l10n.ageYears(ageOn(today, p.dateOfBirth)),
                          if (p.bloodType case final type?) '${l10n.bloodType}: \u2066$type\u2069',
                        ]),
                        style: TextStyle(color: context.nabd.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (warnings.isEmpty) Text(l10n.noConditions, style: TextStyle(color: context.nabd.muted)),
            for (final (label, names) in warnings)
              Text.rich(
                TextSpan(
                  text: '$label: ',
                  style: context.text.labelLarge!.copyWith(color: context.colors.error),
                  children: [TextSpan(text: joinFacts(names), style: context.text.bodyMedium)],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
