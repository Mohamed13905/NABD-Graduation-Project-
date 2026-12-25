import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/attachments.dart';
import '../../../core/widgets/auto_text.dart';
import '../../clinic/clinic_cubit.dart';

String documentKindLabel(L10n l10n, DocumentKind kind) => switch (kind) {
  DocumentKind.lab => l10n.labTest,
  DocumentKind.radiology => l10n.radiology,
  DocumentKind.document => l10n.otherDocument,
};

IconData documentKindIcon(DocumentKind kind) => switch (kind) {
  DocumentKind.lab => Icons.science_outlined,
  DocumentKind.radiology => Icons.document_scanner_outlined,
  DocumentKind.document => Icons.description_outlined,
};

/// With the year, because records are kept for years.
String _dateOf(BuildContext context, DateTime time) {
  final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
  return DateFormat('d MMMM y', L10n.of(context).localeName).format(clock.toClinic(time));
}

class PrescriptionCard extends StatelessWidget {
  const PrescriptionCard(this.prescription, {super.key, required this.specialty, required this.isOpen});

  final PrescriptionDto prescription;
  final String? specialty;
  final bool isOpen;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final p = prescription;
    final muted = context.text.bodyMedium!.copyWith(color: context.nabd.muted);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: isOpen,
        shape: const Border(),
        leading: Icon(Icons.medication_outlined, color: context.nabd.accent),
        title: Text(p.doctorName.of(l10n.localeName)),
        subtitle: Text(joinFacts([_dateOf(context, p.issuedAt), ?specialty]), style: muted),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.diagnosis, style: muted),
          AutoText(p.diagnosis, style: context.text.titleMedium),
          for (final m in p.medications) ...[
            const Divider(height: 24),
            AutoText(m.name, style: context.text.titleMedium),
            for (final (label, value) in [
              (l10n.dosage, m.dosage),
              (l10n.frequency, m.frequency),
              (l10n.duration, m.duration),
              (l10n.instructions, m.instructions),
            ])
              if (value != null && value.trim().isNotEmpty)
                Text.rich(
                  TextSpan(
                    text: '$label: ',
                    style: muted,
                    children: [TextSpan(text: '\u2068$value\u2069', style: context.text.bodyMedium)],
                  ),
                ),
          ],
          if (p.tests.isNotEmpty) ...[
            const Divider(height: 24),
            Text(l10n.requestedTests, style: muted),
            for (final t in p.tests)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  spacing: 8,
                  children: [
                    Icon(documentKindIcon(t.kind), size: 20, color: context.nabd.accent),
                    Expanded(child: Text(joinFacts([t.name, documentKindLabel(l10n, t.kind)]))),
                  ],
                ),
              ),
          ],
          if (p.notes case final notes? when notes.trim().isNotEmpty) ...[
            const Divider(height: 24),
            Text(l10n.doctorNotes, style: muted),
            AutoText(notes),
          ],
        ],
      ),
    );
  }
}

class DocumentCard extends StatelessWidget {
  const DocumentCard(this.document, {super.key, required this.specialty, this.reply});

  final DocumentDto document;
  final String? specialty;

  /// Where a doctor writes the comment. Without it, the card is for the patient.
  final Widget? reply;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final d = document;
    final muted = context.text.bodyMedium!.copyWith(color: context.nabd.muted);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 12,
              children: [
                Icon(documentKindIcon(d.kind), color: context.nabd.accent),
                Expanded(child: Text(joinFacts([documentKindLabel(l10n, d.kind), _dateOf(context, d.createdAt)]))),
              ],
            ),
            AttachmentChip(d.file),
            if (d.patientNote case final note?) AutoText(reply == null ? note : l10n.patientNote(note), style: muted),
            if (d.doctorComment case final comment?) ...[
              Text(l10n.doctorComment, style: context.text.labelLarge!.copyWith(color: context.nabd.success)),
              AutoText(comment),
            ] else if (reply case final reply? when d.specialtyKey != null)
              reply
            else if (reply == null)
              Text(d.specialtyKey == null ? l10n.fileIsPrivate : l10n.fileWaits(specialty ?? d.specialtyKey!), style: muted),
          ],
        ),
      ),
    );
  }
}
