import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../records/presentation/record_cards.dart';
import '../data/patient_repository.dart';
import 'patient_summary.dart';

typedef _Record = ({ProfileDto patient, List<PrescriptionDto> prescriptions, List<DocumentDto> documents, List<SpecialtyDto> specialties});

/// A patient's record as the doctor sees it: who they are, their prescriptions, and the files they shared.
class PatientPage extends StatelessWidget {
  const PatientPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final patients = context.read<PatientRepository>();
    final catalogue = context.read<CatalogueRepository>();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.patientRecord),
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.prescriptionsTab),
              Tab(text: l10n.filesTab),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          // Pushed, so that back returns to this record from wherever it was opened.
          onPressed: () => context.push('/doctor/patients/$id/prescribe'),
          icon: const Icon(Icons.edit_note),
          label: Text(l10n.writePrescription),
        ),
        body: SafeArea(
          child: LoadView<_Record>(
            refresh: patients.changes,
            load: () async {
              final [
                a as ProfileDto,
                b as List<PrescriptionDto>,
                c as List<DocumentDto>,
                d as List<SpecialtyDto>,
              ] = await Future.wait<Object>([
                patients.get(id),
                patients.prescriptions(id),
                patients.documents(id),
                catalogue.specialties(),
              ]);
              return (patient: a, prescriptions: b, documents: c, specialties: d);
            },
            builder: (context, data, reload) {
              String? specialty(String? key) => data.specialties.where((s) => s.key == key).firstOrNull?.name.of(l10n.localeName);
              Widget list(String empty, List<Widget> children) => RefreshIndicator(
                onRefresh: reload,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // The last card stays clear of the button.
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    PatientSummary(data.patient),
                    const SizedBox(height: 16),
                    if (children.isEmpty) Text(empty, style: TextStyle(color: context.nabd.muted)),
                    ...children,
                  ],
                ),
              );
              return TabBarView(
                children: [
                  list(l10n.noPatientPrescriptions, [
                    for (final (i, p) in data.prescriptions.indexed)
                      PrescriptionCard(p, key: ValueKey(p.id), specialty: specialty(p.specialtyKey), isOpen: i == 0),
                  ]),
                  list(l10n.noPatientFiles, [
                    for (final d in data.documents)
                      DocumentCard(
                        d,
                        key: ValueKey(d.file.id),
                        specialty: specialty(d.specialtyKey),
                        reply: BlocProvider(create: (_) => SubmitCubit(), child: _Comment(d.file.id)),
                      ),
                  ]),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Comment extends StatefulWidget {
  const _Comment(this.documentId);

  final String documentId;

  @override
  State<_Comment> createState() => _CommentState();
}

class _CommentState extends State<_Comment> with AutomaticKeepAliveClientMixin {
  final _text = TextEditingController();

  /// What was typed survives scrolling and the other tab.
  @override
  bool get wantKeepAlive => _text.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _text.addListener(updateKeepAlive);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = L10n.of(context);
    final patients = context.read<PatientRepository>();
    return ListenableBuilder(
      listenable: _text,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          TextField(
            controller: _text,
            textDirection: directionOf(_text.text),
            minLines: 1,
            maxLines: 5,
            maxLength: 4000,
            decoration: InputDecoration(labelText: l10n.commentForPatient, counterText: ''),
          ),
          SubmitButton(
            label: l10n.sendComment,
            onPressed: _text.text.trim().isEmpty
                ? null
                : () => context.read<SubmitCubit>().run(() => patients.comment(widget.documentId, _text.text)),
          ),
        ],
      ),
    );
  }
}
