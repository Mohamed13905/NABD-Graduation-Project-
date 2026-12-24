import 'booking_dtos.dart';
import 'enums.dart';
import 'json.dart';

/// `GET /admin/stats`: the visits of one day at the clinic. For doctors, the app counts their own visits the same way.
class DayStatsDto {
  DayStatsDto({required this.date, this.total = 0, this.attended = 0, this.noShow = 0, this.cancelled = 0, this.revenue = 0});

  DayStatsDto.fromJson(Json j)
    : date = DateTime.parse('${j.read<String>('date')}T00:00:00Z'),
      total = j.read('total'),
      attended = j.read('attended'),
      noShow = j.read('noShow'),
      cancelled = j.read('cancelled'),
      revenue = j.decimal('revenue');

  /// Counts the way the server does: a reservation that never became a booking is not a visit.
  factory DayStatsDto.of(DateTime date, Iterable<AppointmentDto> visits) {
    int count(AppointmentStatus status) => visits.where((v) => v.status == status).length;
    final (attended, noShow, cancelled) = (
      count(AppointmentStatus.completed),
      count(AppointmentStatus.noShow),
      count(AppointmentStatus.cancelled),
    );
    return DayStatsDto(
      date: date,
      total: attended + noShow + cancelled + count(AppointmentStatus.confirmed),
      attended: attended,
      noShow: noShow,
      cancelled: cancelled,
    );
  }

  /// Several days in one, under the date of the first.
  factory DayStatsDto.sum(Iterable<DayStatsDto> days) => days.fold(
    DayStatsDto(date: days.first.date),
    (a, b) => DayStatsDto(
      date: a.date,
      total: a.total + b.total,
      attended: a.attended + b.attended,
      noShow: a.noShow + b.noShow,
      cancelled: a.cancelled + b.cancelled,
      revenue: a.revenue + b.revenue,
    ),
  );

  /// Midnight UTC of a day on the clinic's calendar.
  final DateTime date;
  final int total;
  final int attended;
  final int noShow;
  final int cancelled;

  /// Paid and not refunded, in the clinic's currency. Always 0 in a doctor's own figures.
  final double revenue;

  /// Percent of the patients expected who did not come. Null when nobody was.
  int? get noShowPercent => attended + noShow == 0 ? null : (100 * noShow / (attended + noShow)).round();
}
