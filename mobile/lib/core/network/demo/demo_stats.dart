import 'demo_booking.dart';
import 'demo_care.dart';

/// Made-up past visits, the same on each start, so the figures have something to show.
class DemoStats {
  DemoStats(this._booking);

  final DemoBooking _booking;

  DemoAnswer? answer(String method, List<String> path, Map<String, dynamic> query, Map<String, Object?> user) {
    final isAdmin = user['role'] == 'admin';
    switch ((method, path)) {
      case ('GET', ['appointments']) when user['role'] == 'doctor':
        final from = DateTime.parse('${query['from']}T00:00:00Z');
        final to = DateTime.parse('${query['to']}T00:00:00Z').add(const Duration(days: 1));
        return (
          200,
          [
            for (var day = from; day.isBefore(to); day = day.add(const Duration(days: 1)))
              for (var n = 0; n < _count(day); n++) _visit(day, n, user),
            ..._booking.booked.where((a) {
              final start = DateTime.parse('${a['startsAt']}');
              return a['doctorId'] == user['doctorId'] && !start.isBefore(from) && start.isBefore(to);
            }),
          ],
        );
      case ('GET', ['admin', 'stats']) when isAdmin:
        final from = DateTime.parse('${query['from']}T00:00:00Z');
        final to = DateTime.parse('${query['to']}T00:00:00Z');
        return (200, [for (var day = from; !day.isAfter(to); day = day.add(const Duration(days: 1))) _day(day)]);
      // No report: a demo has no Power BI account.
      case ('GET', ['admin', 'power-bi']) when isAdmin:
        return (200, {'url': null});
      default:
        return null;
    }
  }

  /// Closed on Fridays.
  static int _count(DateTime day) => day.weekday == DateTime.friday ? 0 : 2 + day.day * 7 % 5;

  static String _status(DateTime day, int n) => switch ((day.day + n) % 9) {
    0 => 'no_show',
    1 => 'cancelled',
    _ => 'completed',
  };

  static Map<String, Object?> _day(DateTime day) {
    final visits = [for (var n = 0; n < _count(day) * 3; n++) _status(day, n)];
    int count(String status) => visits.where((v) => v == status).length;
    return {
      'date': day.toIso8601String().substring(0, 10),
      'total': visits.length,
      'attended': count('completed'),
      'noShow': count('no_show'),
      'cancelled': count('cancelled'),
      'revenue': (count('completed') + count('no_show')) * 400.0,
    };
  }

  static Map<String, Object?> _visit(DateTime day, int n, Map<String, Object?> user) {
    final start = day.add(Duration(hours: 9, minutes: 30 * n));
    return {
      'id': 'past-${day.toIso8601String()}-$n',
      'patientId': 'seed-3',
      'patientNameEn': 'Karim Fathy',
      'patientNameAr': 'كريم فتحي',
      'doctorId': user['doctorId'],
      'doctorNameEn': user['nameEn'],
      'doctorNameAr': user['nameAr'],
      'specialtyKey': (user['specialtyKeys']! as List).first,
      'branchId': 'b1',
      'branchNameEn': 'Nasr City',
      'branchNameAr': 'مدينة نصر',
      'startsAt': start.toIso8601String(),
      'endsAt': start.add(const Duration(minutes: 30)).toIso8601String(),
      'status': _status(day, n),
      'fee': 400,
      'currency': 'EGP',
      'holdExpiresAt': null,
      'conversationId': null,
    };
  }
}
