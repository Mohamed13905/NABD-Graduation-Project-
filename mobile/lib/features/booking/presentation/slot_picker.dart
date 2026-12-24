import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/load_view.dart';
import '../../clinic/clinic_cubit.dart';
import '../data/booking_repository.dart';

/// The doctor's free days, then the times of one day. Both are on the clinic's clock.
class SlotPicker extends StatefulWidget {
  const SlotPicker({
    super.key,
    required this.doctorId,
    required this.branchId,
    required this.selected,
    required this.onChanged,
    this.refresh,
  });

  final String doctorId;
  final String branchId;
  final DateTime? selected;
  final ValueChanged<DateTime?> onChanged;

  /// Reads the times again, such as after someone else took one.
  final Listenable? refresh;

  @override
  State<SlotPicker> createState() => _SlotPickerState();
}

class _SlotPickerState extends State<SlotPicker> {
  String? _day;

  @override
  Widget build(BuildContext context) {
    final l10n = L10n.of(context);
    final booking = context.read<BookingRepository>();
    final clock = ClinicTime(context.watch<ClinicCubit>().state?.timeZoneId ?? '');
    final muted = TextStyle(color: context.nabd.muted);
    String dayLabel(String key) {
      final date = DateTime.parse(key);
      return clock.day(clock.toUtc(date.year, date.month, date.day, 12), l10n.localeName);
    }

    return LoadView<List<String>>(
      isInline: true,
      load: () => booking.dates(widget.doctorId, widget.branchId),
      builder: (context, days, _) {
        if (days.isEmpty) return Text(l10n.noDays, style: muted);
        final day = days.contains(_day) ? _day! : days.first;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.day, style: context.text.titleSmall),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final d in days)
                    ChoiceChip(
                      label: Text(dayLabel(d)),
                      selected: d == day,
                      onSelected: (_) {
                        setState(() => _day = d);
                        widget.onChanged(null);
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.time, style: context.text.titleSmall),
            const SizedBox(height: 8),
            LoadView<List<SlotDto>>(
              key: ValueKey(day),
              isInline: true,
              refresh: widget.refresh,
              load: () => booking.slots(widget.doctorId, widget.branchId, day),
              builder: (context, slots, _) => !slots.any((s) => s.available)
                  ? Text(l10n.noTimes, style: muted)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final s in slots)
                              ChoiceChip(
                                label: Text(clock.time(s.startsAt)),
                                selected: s.startsAt == widget.selected,
                                onSelected: s.available ? (_) => widget.onChanged(s.startsAt) : null,
                              ),
                          ],
                        ),
                        if (clock.differsFromPhone(slots.first.startsAt)) ...[
                          const SizedBox(height: 8),
                          Text(l10n.clinicTimes, style: muted),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}
