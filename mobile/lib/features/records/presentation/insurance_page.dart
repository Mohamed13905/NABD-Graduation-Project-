import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/load_view.dart';
import '../data/records_repository.dart';

/// The insurance the clinic keeps for the patient. Only the clinic can change it.
class InsurancePage extends StatelessWidget {
  const InsurancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.insuranceTitle)),
      body: SafeArea(
        child: LoadView<ProfileDto>(
          load: context.read<RecordsRepository>().profile,
          builder: (context, profile, reload) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                if (profile.insurance case final insurance?) ...[
                  _Policy(insurance),
                  const SizedBox(height: 16),
                  Text(
                    l10n.insuranceChange,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.nabd.muted),
                  ),
                ] else ...[
                  Icon(Icons.health_and_safety_outlined, size: 56, color: context.nabd.accent),
                  const SizedBox(height: 16),
                  Text(l10n.insuranceNone, textAlign: TextAlign.center, style: context.text.titleMedium),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Policy extends StatelessWidget {
  const _Policy(this.insurance);

  final InsuranceDto insurance;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final isValid = !insurance.validUntil.isBefore(DateUtils.dateOnly(DateTime.now()));
    final color = isValid ? context.nabd.success : context.colors.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              spacing: 12,
              children: [
                Icon(Icons.health_and_safety_outlined, size: 32, color: context.nabd.accent),
                Expanded(child: Text(insurance.provider.of(l10n.localeName), style: context.text.titleLarge)),
                Text(isValid ? l10n.insuranceValid : l10n.insuranceExpired, style: context.text.labelLarge!.copyWith(color: color)),
              ],
            ),
            for (final (label, value) in [
              (l10n.policyNumber, insurance.policyNumber),
              (l10n.coverage, '${insurance.coveragePercent}%'),
              (l10n.validUntil, DateFormat('d MMMM y', l10n.localeName).format(insurance.validUntil)),
            ]) ...[
              const Divider(height: 28),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 16,
                children: [
                  Text(label, style: TextStyle(color: context.nabd.muted)),
                  Text('\u2068$value\u2069', style: context.text.titleMedium),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
