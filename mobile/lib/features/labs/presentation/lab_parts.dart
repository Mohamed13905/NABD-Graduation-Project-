import 'package:flutter_bloc/flutter_bloc.dart';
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
import '../../records/data/records_repository.dart';

/// One step of a lab tool.
class LabCard extends StatelessWidget {
  const LabCard({super.key, required this.children, this.title});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (title case final title?) Semantics(header: true, child: Text(title, style: context.text.titleLarge)),
          ...children,
        ],
      ),
    ),
  );
}

/// A short coloured word. The word says it too, so nobody depends on the colour.
class FlagChip extends StatelessWidget {
  const FlagChip(this.label, {super.key, required this.icon, required this.color});

  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Icon(icon, size: 14, color: color),
        Flexible(
          child: Text(label, style: context.text.labelMedium!.copyWith(color: color)),
        ),
      ],
    ),
  );
}

/// Takes a photo, or a picture or PDF from the phone, and shows it.
class FilePickArea extends StatefulWidget {
  const FilePickArea({super.key, required this.file, required this.onChanged});

  final PickedFile? file;
  final ValueChanged<PickedFile?> onChanged;

  @override
  State<FilePickArea> createState() => _FilePickAreaState();
}

class _FilePickAreaState extends State<FilePickArea> {
  ApiFailure? _failure;

  Future<void> _choose() async {
    try {
      final file = await chooseFile(context);
      if (file == null || !mounted) return;
      setState(() => _failure = null);
      widget.onChanged(file);
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _failure = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final file = widget.file;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (file == null)
          Material(
            color: context.colors.primaryContainer,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _choose,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  spacing: 10,
                  children: [
                    Icon(Icons.add_a_photo_outlined, size: 48, color: context.colors.onPrimaryContainer),
                    Text(
                      l10n.addScan,
                      textAlign: TextAlign.center,
                      style: context.text.titleMedium!.copyWith(color: context.colors.onPrimaryContainer),
                    ),
                    Text(
                      l10n.uploadLimits,
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall!.copyWith(color: context.colors.onPrimaryContainer),
                    ),
                  ],
                ),
              ),
            ),
          )
        else ...[
          if (file.contentType.startsWith('image/'))
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: ColoredBox(
                color: Colors.black,
                child: SizedBox(
                  height: 260,
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Image.memory(
                      file.bytes,
                      fit: BoxFit.contain,
                      semanticLabel: file.name,
                      errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined, color: Colors.white, size: 48),
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PendingFileChip(file: file, onRemove: () => widget.onChanged(null)),
          ),
          OutlinedButton.icon(onPressed: _choose, icon: const Icon(Icons.cached), label: Text(l10n.changeFile)),
        ],
        if (_failure case final failure?) ErrorNote(failure),
      ],
    );
  }
}

/// Sends the file to the doctors of one specialty, through the same upload as the patient's records.
/// Give it a new key for another file.
class SendToDoctor extends StatelessWidget {
  const SendToDoctor({super.key, required this.file, required this.kind, this.note = ''});

  final PickedFile file;
  final DocumentKind kind;
  final String note;

  @override
  Widget build(BuildContext context) {
    final catalogue = context.read<CatalogueRepository>();
    return LoadView<List<SpecialtyDto>>(
      isInline: true,
      load: () async => [...(await catalogue.specialties()).where((s) => s.isActive && s.isBookable)],
      builder: (context, specialties, _) => BlocProvider(create: (_) => SubmitCubit(), child: _SendForm(this, specialties)),
    );
  }
}

class _SendForm extends StatefulWidget {
  const _SendForm(this.what, this.specialties);

  final SendToDoctor what;
  final List<SpecialtyDto> specialties;

  @override
  State<_SendForm> createState() => _SendFormState();
}

class _SendFormState extends State<_SendForm> {
  String? _specialty;
  bool _isSent = false;

  Future<void> _send() async {
    final records = context.read<RecordsRepository>();
    final what = widget.what;
    final isSent = await context.read<SubmitCubit>().run(
      () => records.upload(what.file, kind: what.kind, specialtyKey: _specialty, note: what.note),
    );
    if (isSent && mounted) setState(() => _isSent = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    if (_isSent) return Note(l10n.sentToDoctor);
    final isBusy = context.watch<SubmitCubit>().state.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        AppDropdown<String>(
          label: l10n.reviewSpecialty,
          value: _specialty,
          items: [for (final s in widget.specialties) s.key],
          itemLabel: (key) => widget.specialties.firstWhere((s) => s.key == key).name.of(l10n.localeName),
          onChanged: isBusy ? null : (v) => setState(() => _specialty = v),
        ),
        SubmitButton(label: l10n.sendToDoctor, onPressed: _specialty == null ? null : _send),
      ],
    );
  }
}
