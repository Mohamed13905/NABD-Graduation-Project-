import '../../../core/contracts/clinic_dtos.dart';
import '../../../core/time/clinic_time.dart';

/// Whether a specialty sees patients at a moment, from its doctors' weekly hours. Times are UTC.
class ClinicHours {
  const ClinicHours({this.openUntil, this.nextOpening});

  factory ClinicHours.at(DateTime now, List<DoctorDto> doctors, ClinicTime clock) {
    final today = clock.toClinic(now);
    DateTime? openUntil;
    DateTime? next;
    for (final schedule in doctors.where((d) => d.isActive).expand((d) => d.schedules)) {
      // Today and the same weekday next week, in case today's hours are over.
      for (var day = 0; day <= 7; day++) {
        // Noon, so a clock change at midnight cannot skip or repeat a day.
        final date = DateTime.utc(today.year, today.month, today.day + day, 12);
        if (date.weekday != schedule.weekday) continue;
        final start = clock.toUtc(date.year, date.month, date.day, schedule.start ~/ 60, schedule.start % 60);
        final end = clock.toUtc(date.year, date.month, date.day, schedule.end ~/ 60, schedule.end % 60);
        if (!now.isBefore(start) && now.isBefore(end)) {
          if (openUntil == null || end.isAfter(openUntil)) openUntil = end;
        } else if (start.isAfter(now) && (next == null || start.isBefore(next))) {
          next = start;
        }
      }
    }
    return ClinicHours(openUntil: openUntil, nextOpening: next);
  }

  /// When the last doctor working now finishes, or null when closed.
  final DateTime? openUntil;

  /// The next time a doctor starts, or null when no hours are set.
  final DateTime? nextOpening;

  bool get isOpen => openUntil != null;
}

/// Days with the same hours. [weekdays] are as in [DateTime.weekday], and [times] are minutes after midnight.
typedef DayHours = ({List<int> weekdays, List<(int start, int end)> times});

/// When at least one doctor works at a branch, with the week starting on Saturday.
List<DayHours> weeklyHours(List<DoctorDto> doctors, String branchId) {
  final schedules = [...doctors.where((d) => d.isActive).expand((d) => d.schedules).where((s) => s.branchId == branchId)]
    ..sort((a, b) => a.start - b.start);
  final groups = <String, DayHours>{};
  for (final weekday in const [6, 7, 1, 2, 3, 4, 5]) {
    final times = <(int, int)>[];
    for (final s in schedules.where((s) => s.weekday == weekday)) {
      if (times.isNotEmpty && s.start <= times.last.$2) {
        final (start, end) = times.removeLast();
        times.add((start, s.end > end ? s.end : end));
      } else {
        times.add((s.start, s.end));
      }
    }
    if (times.isNotEmpty) (groups['$times'] ??= (weekdays: [], times: times)).weekdays.add(weekday);
  }
  return [...groups.values];
}
