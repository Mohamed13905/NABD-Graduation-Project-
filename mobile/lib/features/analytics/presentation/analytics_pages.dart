import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/care_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/stats_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/money.dart';
import '../../../core/session/session_manager.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/load_view.dart';
import '../../clinic/clinic_cubit.dart';
import '../../review/data/review_repository.dart';
import '../data/analytics_repository.dart';
import 'figures.dart';
import 'report_page.dart';

ClinicTime _clock(BuildContext context) => ClinicTime(context.read<ClinicCubit>().state?.timeZoneId ?? '');

/// A doctor's own visits and AI reviews. The clinic's Power BI report is for admins, as the server decides.
class DoctorAnalyticsPage extends StatelessWidget {
  const DoctorAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final analytics = context.read<AnalyticsRepository>();
    final reviews = context.read<ReviewRepository>();
    final doctorId = context.read<SessionManager>().user.value?.doctorId;
    final clock = _clock(context);
    return _AnalyticsPage<List<ReviewDto>>(
      title: l10n.myFigures,
      periods: const [7, 30, 60],
      days: (n) => analytics.own(clock, n),
      more: reviews.list,
      kpis: (days, all, sum) {
        final from = days.first.date;
        final decided = all.where((r) => r.decision?.doctorId == doctorId && !_day(clock, r.decision!.at).isBefore(from)).length;
        // The server lists 200 at most, so the count may be higher.
        final plus = all.length >= 200 ? '+' : '';
        return [
          (label: l10n.visitsToday, value: '${days.last.total - days.last.cancelled}', note: null),
          (label: l10n.visits, value: '${sum.total}', note: null),
          ..._attendance(l10n, sum),
          (label: l10n.reviewedByMe, value: '$decided$plus', note: null),
          (
            label: l10n.waitingForReview,
            value: '${all.where((r) => r.status == ConversationStatus.pendingDoctorReview).length}$plus',
            note: l10n.now,
          ),
        ];
      },
    );
  }

  static DateTime _day(ClinicTime clock, DateTime time) => DateTime.parse('${clock.dayKey(time)}T00:00:00Z');
}

/// The clinic's totals and its Power BI report, for admins.
class ClinicAnalyticsPage extends StatelessWidget {
  const ClinicAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final analytics = context.read<AnalyticsRepository>();
    final clock = _clock(context);
    return _AnalyticsPage<Uri?>(
      title: l10n.clinicFigures,
      periods: const [7, 30, 90],
      days: (n) => analytics.clinic(clock, n),
      more: analytics.report,
      kpis: (days, _, sum) => [
        (label: l10n.visits, value: '${sum.total}', note: null),
        // The server's own currency for every payment.
        (label: l10n.revenue, value: money(sum.revenue, 'EGP', l10n.localeName), note: null),
        ..._attendance(l10n, sum),
      ],
      footer: (context, report) => Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          enabled: report != null,
          leading: const Icon(Icons.insert_chart_outlined),
          title: Text(l10n.reportTitle),
          subtitle: Text(report == null ? l10n.reportMissing : l10n.reportBody),
          onTap: report == null ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ReportPage(report))),
        ),
      ),
    );
  }
}

List<Kpi> _attendance(L10n l10n, DayStatsDto sum) => [
  (label: l10n.attended, value: '${sum.attended}', note: null),
  (label: l10n.noShows, value: '${sum.noShow}', note: sum.noShowPercent == null ? null : l10n.ofExpected(sum.noShowPercent!)),
  (label: l10n.cancelledVisits, value: '${sum.cancelled}', note: null),
];

/// The period, the headline numbers and the chart, which both roles share. [T] is what else the page needs.
class _AnalyticsPage<T> extends StatefulWidget {
  const _AnalyticsPage({
    required this.title,
    required this.periods,
    required this.days,
    required this.more,
    required this.kpis,
    this.footer,
  });

  final String title;
  final List<int> periods;
  final Future<List<DayStatsDto>> Function(int days) days;
  final Future<T> Function() more;
  final List<Kpi> Function(List<DayStatsDto> days, T more, DayStatsDto sum) kpis;
  final Widget Function(BuildContext context, T more)? footer;

  @override
  State<_AnalyticsPage<T>> createState() => _AnalyticsPageState<T>();
}

class _AnalyticsPageState<T> extends State<_AnalyticsPage<T>> {
  late int _period = widget.periods[1];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title, overflow: TextOverflow.ellipsis)),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: PeriodChoice(options: widget.periods, value: _period, onChanged: (n) => setState(() => _period = n)),
          ),
          Expanded(
            child: LoadView<(List<DayStatsDto>, T)>(
              key: ValueKey(_period),
              load: () async => (await widget.days(_period), await widget.more()),
              builder: (context, data, reload) {
                final (days, more) = data;
                return RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      KpiGrid(widget.kpis(days, more, DayStatsDto.sum(days))),
                      VisitsChart(days),
                      if (widget.footer case final footer?) ...[const SizedBox(height: 12), footer(context, more)],
                      const SizedBox(height: 12),
                      Text(L10n.of(context).figuresNote, style: context.text.bodySmall!.copyWith(color: context.nabd.muted)),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
