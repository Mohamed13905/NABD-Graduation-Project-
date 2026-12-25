import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/record_dtos.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/auto_text.dart';
import '../../../core/widgets/discard_guard.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../../records/presentation/record_cards.dart';
import '../data/patient_repository.dart';
import 'patient_summary.dart';

/// The server's limit for medications, and for tests.
const _maxRows = 30;

const _commonTests = <TestDraft>[
  (name: 'CBC', kind: DocumentKind.lab),
  (name: 'HbA1c', kind: DocumentKind.lab),
  (name: 'Lipid panel', kind: DocumentKind.lab),
  (name: 'Chest X-Ray', kind: DocumentKind.radiology),
  (name: 'Knee MRI', kind: DocumentKind.radiology),
];

/// Writes a prescription for one patient.
class PrescriptionPage extends StatelessWidget {
  const PrescriptionPage({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context) {
    final patients = context.read<PatientRepository>();
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).writePrescription, overflow: TextOverflow.ellipsis)),
      body: SafeArea(
        child: LoadView<(ProfileDto, List<SpecialtyDto>)>(
          load: () async => (await patients.get(patientId), await catalogue.specialties()),
          builder: (context, data, _) => BlocProvider(
            create: (_) => SubmitCubit(),
            child: _PrescriptionForm(patientId: patientId, patient: data.$1, specialties: data.$2),
          ),
        ),
      ),
    );
  }
}

/// The five fields of one medication.
class _Medication {
  final name = TextEditingController();
  final dosage = TextEditingController();
  final frequency = TextEditingController();
  final duration = TextEditingController();
  final instructions = TextEditingController();

  late final _all = [name, dosage, frequency, duration, instructions];

  bool get isEmpty => _all.every((c) => c.text.trim().isEmpty);

  MedicationDraft get draft =>
      (name: name.text, dosage: dosage.text, frequency: frequency.text, duration: duration.text, instructions: instructions.text);

  void dispose() {
    for (final c in _all) {
      c.dispose();
    }
  }
}

class _PrescriptionForm extends StatefulWidget {
  const _PrescriptionForm({required this.patientId, required this.patient, required this.specialties});

  final String patientId;
  final ProfileDto patient;
  final List<SpecialtyDto> specialties;

  @override
  State<_PrescriptionForm> createState() => _PrescriptionFormState();
}

class _PrescriptionFormState extends State<_PrescriptionForm> {
  final _form = GlobalKey<FormState>();
  final _diagnosis = TextEditingController();
  final _notes = TextEditingController();
  final _testName = TextEditingController();
  final _medications = [_Medication()];

  /// Removed rows. Their fields may still be on screen for a frame.
  final _removed = <_Medication>[];
  late final _keys = context.read<SessionManager>().user.value?.specialtyKeys ?? const <String>[];
  late String? _specialty = _keys.length == 1 ? _keys.single : null;
  DocumentKind _testKind = DocumentKind.lab;
  List<TestDraft> _tests = [];
  bool _isEmpty = false;

  @override
  void dispose() {
    for (final c in [_diagnosis, _notes, _testName]) {
      c.dispose();
    }
    for (final m in [..._medications, ..._removed]) {
      m.dispose();
    }
    super.dispose();
  }

  bool get _isDirty =>
      _tests.isNotEmpty || _medications.any((m) => !m.isEmpty) || [_diagnosis, _notes, _testName].any((c) => c.text.trim().isNotEmpty);

  void _addTest(TestDraft test) {
    if (_tests.length >= _maxRows || test.name.isEmpty || _tests.any((t) => t.name == test.name)) return;
    setState(() => _tests = [..._tests, test]);
  }

  /// A name typed but not added yet counts too.
  void _addTyped() {
    _addTest((name: _testName.text.trim(), kind: _testKind));
    _testName.clear();
  }

  Future<void> _send() async {
    _addTyped();
    final medications = [
      for (final m in _medications)
        if (!m.isEmpty) m.draft,
    ];
    setState(() => _isEmpty = medications.isEmpty && _tests.isEmpty);
    if (!_form.currentState!.validate() || _isEmpty) return;
    FocusScope.of(context).unfocus();
    final l10n = L10n.of(context);
    final name = widget.patient.name.of(l10n.localeName);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(name: name, medications: medications, tests: _tests),
    );
    if (confirmed != true || !mounted) return;
    final patients = context.read<PatientRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final isSent = await context.read<SubmitCubit>().run(
      () => patients.prescribe(
        patientId: widget.patientId,
        specialtyKey: _specialty!,
        diagnosis: _diagnosis.text,
        notes: _notes.text,
        medications: medications,
        tests: _tests,
      ),
    );
    if (!isSent || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text(l10n.prescriptionSent(name))));
    Navigator.pop(context);
  }

  Widget _text(String label, TextEditingController controller, {int max = 200, int lines = 1, String? Function()? check, String? hint}) =>
      LabeledField(
        label: label,
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) => TextFormField(
            controller: controller,
            textDirection: directionOf(controller.text),
            maxLength: max,
            minLines: lines,
            maxLines: lines == 1 ? 1 : 6,
            decoration: InputDecoration(counterText: '', hintText: hint),
            validator: check == null ? null : (_) => check(),
          ),
        ),
      );

  Widget _medicationCard(int i, _Medication m, L10n l10n) {
    // An unused row is left out. A started one needs its main facts.
    String? needed(TextEditingController c) => !m.isEmpty && c.text.trim().isEmpty ? l10n.fieldNeeded : null;
    return Card(
      key: ObjectKey(m),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              children: [
                Expanded(child: Text(l10n.medicationNumber(i + 1), style: context.text.titleMedium)),
                if (_medications.length > 1)
                  IconButton(
                    tooltip: l10n.removeMedication,
                    onPressed: () => setState(() => _removed.add(_medications.removeAt(i))),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            _text(l10n.medicationName, m.name, check: () => needed(m.name)),
            _text(l10n.dosage, m.dosage, check: () => needed(m.dosage)),
            _text(l10n.frequency, m.frequency, check: () => needed(m.frequency)),
            _text(l10n.durationOptional, m.duration),
            _text(l10n.instructionsOptional, m.instructions),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return DiscardGuard(
      isDirty: () => _isDirty,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              PatientSummary(widget.patient),
              if (_keys.length > 1)
                AppDropdown<String>(
                  label: l10n.specialty,
                  value: _specialty,
                  items: _keys,
                  itemLabel: (key) => widget.specialties.where((s) => s.key == key).firstOrNull?.name.of(l10n.localeName) ?? key,
                  onChanged: (key) => setState(() => _specialty = key),
                ),
              _text(l10n.diagnosis, _diagnosis, max: 4000, lines: 2, check: () => _diagnosis.text.trim().isEmpty ? l10n.fieldNeeded : null),
              for (final (i, m) in _medications.indexed) _medicationCard(i, m, l10n),
              if (_medications.length < _maxRows)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _medications.add(_Medication())),
                  icon: const Icon(Icons.add),
                  label: Text(l10n.addMedication),
                ),
              Text(l10n.requestedTests, style: context.text.titleMedium),
              Wrap(
                spacing: 8,
                children: [
                  for (final kind in [DocumentKind.lab, DocumentKind.radiology])
                    ChoiceChip(
                      label: Text(documentKindLabel(l10n, kind)),
                      selected: _testKind == kind,
                      onSelected: (_) => setState(() => _testKind = kind),
                    ),
                ],
              ),
              TextField(
                controller: _testName,
                maxLength: 200,
                onSubmitted: (_) => _addTyped(),
                decoration: InputDecoration(
                  labelText: l10n.testName,
                  counterText: '',
                  suffixIcon: IconButton(tooltip: l10n.addTest, onPressed: _addTyped, icon: const Icon(Icons.add_circle_outline)),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _tests)
                    InputChip(
                      avatar: Icon(documentKindIcon(t.kind), size: 18, color: context.nabd.accent),
                      label: Text(t.name),
                      onDeleted: () => setState(() => _tests = [..._tests.where((x) => x != t)]),
                      deleteButtonTooltipMessage: l10n.removeTest,
                    ),
                  for (final t in _commonTests)
                    if (!_tests.any((x) => x.name == t.name))
                      ActionChip(avatar: const Icon(Icons.add, size: 18), label: Text(t.name), onPressed: () => _addTest(t)),
                ],
              ),
              _text(l10n.notesOptional, _notes, max: 4000, lines: 3),
              if (_isEmpty) Note(l10n.prescriptionEmpty, isError: true),
              BlocBuilder<SubmitCubit, SubmitState>(
                builder: (context, state) =>
                    state.failure?.kind == FailureKind.timeout ? Note(l10n.prescriptionUnsure) : const SizedBox.shrink(),
              ),
              SubmitButton(label: l10n.sendPrescription, onPressed: _specialty == null ? null : _send),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.name, required this.medications, required this.tests});

  final String name;
  final List<MedicationDraft> medications;
  final List<TestDraft> tests;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.sendPrescriptionQuestion(name)),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final m in medications) AutoText('• ${joinFacts([m.name.trim(), m.dosage.trim(), m.frequency.trim()])}'),
          for (final t in tests) AutoText('• ${t.name}'),
          Text(l10n.prescriptionFinal, style: TextStyle(color: context.nabd.muted)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(l10n.send)),
      ],
    );
  }
}
