import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/feature_tile.dart';
import '../../../core/widgets/forms.dart';
import '../data/analysis_service.dart';
import '../data/sample_scan.dart';
import 'lab_parts.dart';

/// Radiology and imaging scans: the type, the picture, the AI's findings, and a doctor's review.
class RadiologyPage extends StatefulWidget {
  const RadiologyPage({super.key});

  @override
  State<RadiologyPage> createState() => _RadiologyPageState();
}

class _RadiologyPageState extends State<RadiologyPage> {
  var _modality = Modality.xray;
  PickedFile? _file;
  ScanReport? _report;
  ApiFailure? _failure;
  bool _isBusy = false;
  bool _isNotConnected = false;
  bool _showsSample = false;

  /// An answer for a scan that was changed meanwhile is thrown away.
  int _run = 0;

  void _change({Modality? modality, PickedFile? file}) => setState(() {
    _run++;
    _modality = modality ?? _modality;
    _file = file;
    _report = _failure = null;
    _isBusy = _isNotConnected = _showsSample = false;
  });

  Future<void> _analyze() async {
    final run = ++_run;
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    ScanReport? report;
    ApiFailure? failure;
    try {
      report = await context.read<AnalysisService>().scan(_file!, _modality, L10n.of(context).localeName);
    } on ApiFailure catch (e) {
      failure = e;
    }
    if (!mounted || run != _run) return;
    setState(() {
      _isBusy = false;
      _report = report;
      _failure = failure;
      _isNotConnected = report == null && failure == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final file = _file;
    String nameOf(Modality m) => switch (m) {
      Modality.xray => l10n.scanXray,
      Modality.ct => l10n.scanCt,
      Modality.mri => l10n.scanMri,
      Modality.ultrasound => l10n.scanUltrasound,
    };
    return Scaffold(
      appBar: AppBar(title: FitTitle(l10n.radiologyTitle)),
      body: SafeArea(
        child: PageColumn(
          children: [
            Text(l10n.radiologyLead),
            LabCard(
              title: l10n.scanType,
              children: [
                TileGrid(
                  minWidth: 110,
                  children: [
                    for (final (m, icon) in [
                      (Modality.xray, Icons.accessibility_new),
                      (Modality.ct, Icons.donut_large),
                      (Modality.mri, Icons.psychology_outlined),
                      (Modality.ultrasound, Icons.waves),
                    ])
                      _ModalityBox(
                        icon: icon,
                        label: nameOf(m),
                        isSelected: _modality == m,
                        onTap: () => _change(modality: m, file: file),
                      ),
                  ],
                ),
                FilePickArea(
                  file: file,
                  onChanged: (f) => _change(file: f),
                ),
                FilledButton.icon(
                  onPressed: file == null || _isBusy ? null : _analyze,
                  icon: _isBusy
                      ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : const Icon(Icons.auto_awesome),
                  label: Text(l10n.analyzeAi),
                ),
              ],
            ),
            LabCard(
              title: l10n.aiFindings,
              children: [
                if (file == null)
                  OutlinedButton(
                    onPressed: () => setState(() => _showsSample = !_showsSample),
                    child: Text(_showsSample ? l10n.hideSample : l10n.showSample, textAlign: TextAlign.center),
                  ),
                if (_showsSample) Note(l10n.sampleOnly, isError: true),
                if (_isNotConnected) Note(l10n.scanNotConnected),
                if (_failure case final failure?) ErrorNote(failure),
                _Report(_showsSample ? sampleScan(l10n.localeName) : _report),
                Text(l10n.aiDisclaimer, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
              ],
            ),
            if (file != null)
              LabCard(
                title: l10n.doctorReview,
                children: [
                  SendToDoctor(key: ObjectKey((file, _modality)), file: file, kind: DocumentKind.radiology, note: nameOf(_modality)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ModalityBox extends StatelessWidget {
  const _ModalityBox({required this.icon, required this.label, required this.isSelected, required this.onTap});

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? context.colors.onPrimaryContainer : context.colors.onSurface;
    return Semantics(
      button: true,
      selected: isSelected,
      child: Material(
        color: isSelected ? context.colors.primaryContainer : context.colors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: isSelected ? context.nabd.accent : context.colors.outline, width: isSelected ? 2 : 1),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(
              spacing: 8,
              children: [
                Icon(icon, size: 30, color: isSelected ? color : context.nabd.accent),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: context.text.labelLarge!.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Findings, summary and next step. Every part shows a dash until there is a report.
class _Report extends StatelessWidget {
  const _Report(this.report);

  final ScanReport? report;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget part(String title, List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        const Divider(height: 8),
        Text(title, style: context.text.titleMedium),
        ...children.isEmpty ? [Text('—', style: TextStyle(color: context.nabd.muted))] : children,
      ],
    );
    return Column(
      spacing: 10,
      children: [
        part(l10n.findingsLabel, [
          for (final f in report?.findings ?? const <ScanFinding>[])
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('${f.area}: ${f.detail}'),
                switch (f.flag) {
                  FindingFlag.normal => FlagChip(l10n.flagNormal, icon: Icons.check_circle_outline, color: context.nabd.success),
                  FindingFlag.attention => FlagChip(l10n.flagAttention, icon: Icons.priority_high, color: context.colors.error),
                  FindingFlag.unclear => FlagChip(l10n.flagUnclear, icon: Icons.help_outline, color: context.nabd.warning),
                },
              ],
            ),
        ]),
        part(l10n.plainSummary, [if (report case final r?) Text(r.summary)]),
        part(l10n.nextStep, [if (report case final r?) Text(r.nextStep)]),
      ],
    );
  }
}
