import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/attachments.dart';
import '../../../core/widgets/forms.dart';
import '../../../core/widgets/load_view.dart';
import '../../../core/widgets/submit_cubit.dart';
import '../../clinic/data/catalogue_repository.dart';
import '../data/records_repository.dart';
import 'record_cards.dart';

/// Adds a test result, scan or other file, for the patient alone or for the doctors of one specialty.
class UploadPage extends StatelessWidget {
  const UploadPage({super.key});

  @override
  Widget build(BuildContext context) {
    final catalogue = context.read<CatalogueRepository>();
    return Scaffold(
      appBar: AppBar(title: Text(L10n.of(context).uploadTitle)),
      body: SafeArea(
        child: LoadView<List<SpecialtyDto>>(
          load: () async => [...(await catalogue.specialties()).where((s) => s.isActive && s.isBookable)],
          builder: (context, specialties, _) => BlocProvider(create: (_) => SubmitCubit(), child: _UploadForm(specialties)),
        ),
      ),
    );
  }
}

class _UploadForm extends StatefulWidget {
  const _UploadForm(this.specialties);

  final List<SpecialtyDto> specialties;

  @override
  State<_UploadForm> createState() => _UploadFormState();
}

class _UploadFormState extends State<_UploadForm> {
  final _note = TextEditingController();
  PickedFile? _file;
  ApiFailure? _fileFailure;
  var _kind = DocumentKind.lab;

  /// Empty means only the patient.
  var _specialty = '';

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    try {
      final file = await chooseFile(context);
      if (file == null || !mounted) return;
      setState(() {
        _file = file;
        _fileFailure = null;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _fileFailure = e);
    }
  }

  Future<void> _send() async {
    final records = context.read<RecordsRepository>();
    final done = L10n.of(context).uploadDone;
    final sent = await context.read<SubmitCubit>().run(
      () => records.upload(_file!, kind: _kind, specialtyKey: _specialty.isEmpty ? null : _specialty, note: _note.text),
    );
    if (!sent || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
    context.go('/patient/records');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final isBusy = context.watch<SubmitCubit>().state.busy;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: isBusy ? null : _choose,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  spacing: 10,
                  children: [
                    Icon(Icons.cloud_upload_outlined, size: 48, color: context.nabd.accent),
                    Text(l10n.uploadChoose, textAlign: TextAlign.center, style: context.text.titleMedium),
                    Text(
                      l10n.uploadLimits,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.nabd.muted),
                    ),
                    if (_file case final file?) PendingFileChip(file: file, onRemove: isBusy ? null : () => setState(() => _file = null)),
                  ],
                ),
              ),
            ),
          ),
          if (_fileFailure case final failure?) ErrorNote(failure),
          AppDropdown<DocumentKind>(
            label: l10n.fileKind,
            value: _kind,
            items: DocumentKind.values,
            itemLabel: (k) => documentKindLabel(l10n, k),
            onChanged: isBusy ? null : (v) => _kind = v!,
          ),
          AppDropdown<String>(
            label: l10n.whoSees,
            value: _specialty,
            items: ['', for (final s in widget.specialties) s.key],
            itemLabel: (key) =>
                key.isEmpty ? l10n.onlyMe : l10n.doctorsOf(widget.specialties.firstWhere((s) => s.key == key).name.of(l10n.localeName)),
            onChanged: isBusy ? null : (v) => setState(() => _specialty = v!),
          ),
          Text(_specialty.isEmpty ? l10n.onlyMeHint : l10n.sharedHint, style: TextStyle(color: context.nabd.muted)),
          LabeledField(
            label: l10n.noteOptional,
            child: TextField(controller: _note, enabled: !isBusy, minLines: 2, maxLines: 5, maxLength: 1000),
          ),
          SubmitButton(label: l10n.uploadSend, onPressed: _file == null ? null : _send),
        ],
      ),
    );
  }
}
