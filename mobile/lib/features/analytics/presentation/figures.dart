import 'dart:math';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/stats_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';

/// One headline number.
typedef Kpi = ({String label, String value, String? note});

/// Two cards side by side, or one below the other when the text is large.
class KpiGrid extends StatelessWidget {
  const KpiGrid(this.items, {super.key});

  final List<Kpi> items;

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.textScalerOf(context).scale(1) > 1.3 ? 1 : 2;
    return Column(
      children: [
        for (var i = 0; i < items.length; i += columns)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (var c = 0; c < columns; c++)
                    Expanded(child: i + c < items.length ? _KpiCard(items[i + c]) : const SizedBox.shrink()),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard(this.kpi);

  final Kpi kpi;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(kpi.label, style: context.text.bodyMedium!.copyWith(color: context.nabd.muted)),
            const SizedBox(height: 4),
            // A long amount shrinks instead of breaking in two.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(kpi.value, style: context.text.headlineMedium),
            ),
            if (kpi.note case final note?) Text(note, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
          ],
        ),
      ),
    ),
  );
}

/// Visits over time, one bar for each day, or for each week in a long period. Tap a bar to read it.
class VisitsChart extends StatelessWidget {
  const VisitsChart(this.days, {super.key});

  static const _height = 140.0;

  final List<DayStatsDto> days;

  /// More bars than this would be too thin to tap.
  static const _mostBars = 31;

  /// Whole weeks that end today, so the last bar is as long as the others. The oldest week may be shorter.
  static List<DayStatsDto> bars(List<DayStatsDto> days) {
    if (days.length <= _mostBars) return days;
    final first = days.length % 7;
    return [
      if (first > 0) DayStatsDto.sum(days.take(first)),
      for (var i = first; i < days.length; i += 7) DayStatsDto.sum(days.sublist(i, i + 7)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final shown = bars(days);
    final isWeekly = shown.length < days.length;
    final most = shown.map((d) => d.total).fold(0, max);
    final format = DateFormat('d MMM', l10n.localeName);
    final muted = context.text.bodySmall!.copyWith(color: context.nabd.muted);
    String name(DayStatsDto d) => isWeekly ? l10n.weekFrom(format.format(d.date)) : format.format(d.date);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(isWeekly ? l10n.visitsPerWeek : l10n.visitsPerDay, style: context.text.titleMedium),
            const SizedBox(height: 12),
            if (most == 0)
              Text(l10n.noVisitsInPeriod, style: muted)
            else ...[
              // The line at the top is the highest bar.
              Text('$most', style: muted),
              Container(
                height: _height,
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: context.colors.outline.withValues(alpha: 0.5)),
                    bottom: BorderSide(color: context.colors.outline),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 2,
                  children: [
                    for (final d in shown)
                      Expanded(
                        // The whole column answers a tap, not only the bar.
                        child: Tooltip(
                          message: '${name(d)}\n${l10n.visitCount(d.total)}',
                          triggerMode: TooltipTriggerMode.tap,
                          showDuration: const Duration(seconds: 3),
                          child: ColoredBox(
                            color: Colors.transparent,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: d.total / most,
                                child: Container(
                                  constraints: const BoxConstraints(maxWidth: 24),
                                  decoration: BoxDecoration(
                                    color: context.nabd.accent,
                                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(format.format(shown.first.date), style: muted),
                  Text(format.format(shown.last.date), style: muted),
                ],
              ),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                shape: const Border(),
                title: Text(l10n.showNumbers, style: context.text.labelLarge),
                children: [
                  for (final d in shown.reversed.where((d) => d.total > 0))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        spacing: 12,
                        children: [
                          Expanded(child: Text(name(d))),
                          Text(l10n.visitCount(d.total)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PeriodChoice extends StatelessWidget {
  const PeriodChoice({super.key, required this.options, required this.value, required this.onChanged});

  final List<int> options;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final n in options) ChoiceChip(label: Text(L10n.of(context).lastDays(n)), selected: n == value, onSelected: (_) => onChanged(n)),
    ],
  );
}
