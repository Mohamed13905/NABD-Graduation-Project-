import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/enums.dart';
import '../../../core/error/api_failure.dart';
import '../../../core/files/picked_file.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_dropdown.dart';
import '../../../core/widgets/feature_tile.dart';
import '../../../core/widgets/forms.dart';
import '../data/analysis_service.dart';
import '../data/lab_reference.dart';
import 'lab_parts.dart';

/// Lab tests: a report to upload or values to type, each compared with its range, and what that means in plain words.
class LabResultsPage extends StatefulWidget {
  const LabResultsPage({super.key});

  @override
  State<LabResultsPage> createState() => _LabResultsPageState();
}

class _LabResultsPageState extends State<LabResultsPage> {
  final _readings = <LabReading>[];
  bool _isTyping = false;
  PickedFile? _file;
  ApiFailure? _failure;
  bool _isBusy = false;
  bool _isNotConnected = false;
  int _run = 0;

  void _change(PickedFile? file) => setState(() {
    _run++;
    _file = file;
    _failure = null;
    _isBusy = _isNotConnected = false;
  });

  Future<void> _read() async {
    final run = ++_run;
    setState(() {
      _isBusy = true;
      _failure = null;
    });
    List<LabReading>? found;
    ApiFailure? failure;
    try {
      found = await context.read<AnalysisService>().lab(_file!, L10n.of(context).localeName);
    } on ApiFailure catch (e) {
      failure = e;
    }
    if (!mounted || run != _run) return;
    setState(() {
      _isBusy = false;
      _failure = failure;
      _isNotConnected = found == null && failure == null;
      _readings.addAll(found ?? const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final file = _file;
    return Scaffold(
      appBar: AppBar(title: FitTitle(l10n.labResultsTitle)),
      body: SafeArea(
        child: PageColumn(
          children: [
            Text(l10n.labResultsLead),
            LabCard(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (isTyping, label) in [(false, l10n.uploadReport), (true, l10n.typeValues)])
                      ChoiceChip(
                        label: Text(label),
                        selected: _isTyping == isTyping,
                        onSelected: (_) => setState(() => _isTyping = isTyping),
                      ),
                  ],
                ),
                if (_isTyping)
                  _ManualEntry(onAdd: (r) => setState(() => _readings.add(r)))
                else ...[
                  FilePickArea(file: file, onChanged: _change),
                  FilledButton.icon(
                    onPressed: file == null || _isBusy ? null : _read,
                    icon: _isBusy
                        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Icon(Icons.auto_awesome),
                    label: Text(l10n.readReport),
                  ),
                  if (_isNotConnected) Note(l10n.labNotConnected),
                  if (_failure case final failure?) ErrorNote(failure),
                ],
              ],
            ),
            if (file != null && !_isTyping)
              LabCard(
                title: l10n.doctorReview,
                children: [SendToDoctor(key: ObjectKey(file), file: file, kind: DocumentKind.lab)],
              ),
            LabCard(
              title: l10n.yourResults,
              children: [
                if (_readings.isEmpty) Text(l10n.noResults, style: TextStyle(color: context.nabd.muted)),
                for (final r in _readings) _ReadingRow(r, onRemove: () => setState(() => _readings.remove(r))),
                if (_readings.isNotEmpty) _PlainWords(_readings),
                Text(l10n.valuesNotSaved, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _nameOf(LabReading r, L10n l10n) => LabTest.of(r.key)?.name.of(l10n.localeName) ?? r.name;

class _ManualEntry extends StatefulWidget {
  const _ManualEntry({required this.onAdd});

  final ValueChanged<LabReading> onAdd;

  @override
  State<_ManualEntry> createState() => _ManualEntryState();
}

class _ManualEntryState extends State<_ManualEntry> {
  final _form = GlobalKey<FormState>();
  final _value = TextEditingController();
  final _low = TextEditingController();
  final _high = TextEditingController();
  late LabTest _test;

  @override
  void initState() {
    super.initState();
    _choose(labTests.first);
  }

  @override
  void dispose() {
    _value.dispose();
    _low.dispose();
    _high.dispose();
    super.dispose();
  }

  void _choose(LabTest test) {
    String text(double? n) => n == null ? '' : numberText(n);
    _test = test;
    _value.clear();
    _low.text = text(test.low);
    _high.text = text(test.high);
  }

  /// Arabic phones type Arabic digits and a decimal comma.
  static double? _parse(String text) => double.tryParse(
    text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}').replaceAll(RegExp('[,٫]'), '.'),
  );

  void _add() {
    if (!_form.currentState!.validate()) return;
    widget.onAdd(
      LabReading(
        key: _test.key,
        name: _test.name.en,
        value: _parse(_value.text)!,
        unit: _test.unit,
        low: _parse(_low.text),
        high: _parse(_high.text),
      ),
    );
    _value.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    Widget number(String label, TextEditingController controller, {bool isRequired = false}) => LabeledField(
      label: label,
      child: TextFormField(
        controller: controller,
        textDirection: TextDirection.ltr,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩.,٫]')), LengthLimitingTextInputFormatter(8)],
        validator: (text) => (text!.trim().isEmpty ? isRequired : _parse(text) == null) ? l10n.enterNumber : null,
      ),
    );
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          AppDropdown<LabTest>(
            label: l10n.testLabel,
            value: _test,
            items: labTests,
            itemLabel: (t) => '${t.name.of(l10n.localeName)} (${t.unit})',
            onChanged: (t) => setState(() => _choose(t!)),
          ),
          number('${l10n.yourResult} (${_test.unit})', _value, isRequired: true),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: number(l10n.rangeFrom, _low)),
              Expanded(child: number(l10n.rangeTo, _high)),
            ],
          ),
          Text(l10n.rangesDiffer, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
          FilledButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: Text(l10n.addResult)),
        ],
      ),
    );
  }
}

class _ReadingRow extends StatelessWidget {
  const _ReadingRow(this.reading, {required this.onRemove});

  final LabReading reading;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final name = _nameOf(reading, l10n);
    // Numbers and units read left to right in Arabic too.
    String ltr(String text) => '\u2066$text\u2069';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(name, style: context.text.titleMedium),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(ltr('${numberText(reading.value)} ${reading.unit}')),
                  switch (flagOf(reading.value, reading.low, reading.high)) {
                    LabFlag.low => FlagChip(l10n.flagLow, icon: Icons.arrow_downward, color: context.nabd.warning),
                    LabFlag.normal => FlagChip(l10n.flagNormal, icon: Icons.check_circle_outline, color: context.nabd.success),
                    LabFlag.high => FlagChip(l10n.flagHigh, icon: Icons.arrow_upward, color: context.colors.error),
                    LabFlag.noRange => FlagChip(l10n.flagNoRange, icon: Icons.help_outline, color: context.nabd.muted),
                  },
                ],
              ),
              Text(
                l10n.rangeLabel(ltr(rangeText(reading.low, reading.high))),
                style: context.text.bodySmall!.copyWith(color: context.nabd.muted),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: l10n.removeResult(name),
          color: context.colors.error,
          onPressed: onRemove,
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }
}

/// What the results mean in plain words. Written from fixed sentences, not by AI.
class _PlainWords extends StatelessWidget {
  const _PlainWords(this.readings);

  final List<LabReading> readings;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final outside = [
      for (final r in readings)
        if (flagOf(r.value, r.low, r.high) case final flag && (LabFlag.low || LabFlag.high)) (r, flag),
    ];
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: context.colors.primaryContainer, borderRadius: BorderRadius.circular(20)),
        child: DefaultTextStyle.merge(
          style: TextStyle(color: context.colors.onPrimaryContainer),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(l10n.plainWords, style: context.text.titleMedium!.copyWith(color: context.colors.onPrimaryContainer)),
              Text(outside.isEmpty ? l10n.allInRange : l10n.outsideRange(outside.length, readings.length)),
              for (final (r, flag) in outside)
                Text(
                  '• ${_nameOf(r, l10n)}${switch (LabTest.of(r.key)) {
                    final test? => ' (${test.about.of(l10n.localeName)})',
                    null => '',
                  }}: ${flag == LabFlag.high ? l10n.aboveRange : l10n.belowRange}',
                ),
              Text(l10n.notDiagnosis, style: context.text.bodySmall!.copyWith(color: context.colors.onPrimaryContainer)),
            ],
          ),
        ),
      ),
    );
  }
}
