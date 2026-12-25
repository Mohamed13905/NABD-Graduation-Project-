import 'dart:async';

import '../../live/live_service.dart';
import '../../time/clinic_time.dart';
import 'demo_booking.dart';
import 'demo_care.dart';
import 'demo_messages.dart';

/// Today's line for Dr. Sara, with the server's rules. After a patient checks in it moves by itself,
/// until someone signs in as the doctor and moves it.
class DemoQueue {
  DemoQueue(this._live, this._booking);

  static const _sara = '00000000-0000-0000-0000-000000000302';
  static const _pace = Duration(seconds: 6);

  final DemoLive _live;
  final DemoBooking _booking;
  final _clock = ClinicTime('Africa/Cairo');
  Timer? _timer;

  late final _tickets = [
    _ticket('seed-1', 'Hany Samir', 'هاني سمير', _sara, 1, status: 'in_consultation'),
    _ticket('seed-2', 'Laila Omar', 'ليلى عمر', _sara, 2),
  ];

  static Map<String, Object?> _ticket(
    Object? patientId,
    Object? en,
    Object? ar,
    Object? doctorId,
    int number, {
    String status = 'waiting',
    Object? appointmentId = 'seed',
    Object? startsAt,
  }) => {
    'id': '00000000-0000-0000-0005-${'$doctorId'.substring(33)}${'$number'.padLeft(9, '0')}',
    'number': number,
    'status': status,
    'appointmentId': appointmentId,
    'startsAt': startsAt ?? DateTime.now().toUtc().toIso8601String(),
    'patientId': patientId,
    'patientNameEn': en,
    'patientNameAr': ar,
    'doctorId': doctorId,
  };

  static DemoAnswer _problem(int status, String code) => (status, {'status': status, 'code': code});

  List<Map<String, Object?>> _line(Object? doctorId) => [..._tickets.where((t) => t['doctorId'] == doctorId)];

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, Map<String, Object?> user) {
    if (path.first != 'queue') return null;
    final isDoctor = user['role'] == 'doctor';
    final line = _line(user['doctorId']);
    // The doctor is here, so the line waits for them.
    if (isDoctor && method == 'POST') _timer?.cancel();
    switch ((method, path)) {
      case ('GET', ['queue', 'mine']) when !isDoctor:
        return (200, [..._tickets.where((t) => t['patientId'] == user['patientId']).map(_mine)]);
      case ('POST', ['queue', 'check-in']) when !isDoctor:
        return _checkIn(_booking.booked.where((a) => a['id'] == body['appointmentId'] && a['patientId'] == user['patientId']).firstOrNull);
      case ('GET', ['queue']) when isDoctor:
        return (200, line);
      case ('POST', ['queue', 'next']) when isDoctor:
        final next = line.where((t) => t['status'] == 'waiting').firstOrNull;
        return next == null ? _problem(409, 'queue.empty') : _move(next, 'call');
      case ('POST', ['queue', final id, final step]) when isDoctor:
        final ticket = line.where((t) => t['id'] == id).firstOrNull;
        return ticket == null ? _problem(404, 'queue.not_found') : _move(ticket, step);
      default:
        return null;
    }
  }

  Map<String, Object?> _mine(Map<String, Object?> t) {
    final line = _line(t['doctorId']);
    final doctor = DemoCare.demoDoctors().firstWhere((d) => d['id'] == t['doctorId']);
    return {
      ...t,
      'ahead': line.where((x) => (x['number']! as int) < (t['number']! as int) && _isOpen(x)).length,
      'servingNumber': line.where((x) => x['status'] == 'in_consultation').firstOrNull?['number'],
      'doctorNameEn': doctor['nameEn'],
      'doctorNameAr': doctor['nameAr'],
    };
  }

  static bool _isOpen(Map<String, Object?> t) => const {'waiting', 'in_consultation'}.contains(t['status']);

  DemoAnswer _checkIn(Map<String, Object?>? visit) {
    if (visit == null) return _problem(404, 'appointment.not_found');
    final now = DateTime.now();
    final start = DateTime.parse('${visit['startsAt']}');
    if (_clock.dayKey(start) != _clock.dayKey(now)) return _problem(409, 'queue.wrong_day');
    final existing = _tickets.where((t) => t['appointmentId'] == visit['id']).firstOrNull;
    if (existing != null) return (200, existing['id']);
    if (now.isBefore(start.subtract(const Duration(hours: 1)))) return _problem(409, 'queue.too_early');
    final doctorId = visit['doctorId'];
    final last = _line(doctorId).lastOrNull?['number'] as int? ?? 0;
    final ticket = _ticket(
      visit['patientId'],
      visit['patientNameEn'],
      visit['patientNameAr'],
      doctorId,
      last + 1,
      appointmentId: visit['id'],
      startsAt: visit['startsAt'],
    );
    _tickets.add(ticket);
    _changed();
    _timer?.cancel();
    _timer = Timer.periodic(_pace, (_) => _step(ticket));
    return (200, ticket['id']);
  }

  /// Finishes one patient and calls the next, up to the end of [last]'s visit.
  void _step(Map<String, Object?> last) {
    final line = _line(last['doctorId']);
    final current = line.where((t) => t['status'] == 'in_consultation').firstOrNull;
    if (current != null) _move(current, 'finish');
    final next = line.where((t) => t['status'] == 'waiting').firstOrNull;
    if (_isOpen(last) && next != null) {
      _move(next, 'call');
    } else {
      _timer?.cancel();
    }
  }

  DemoAnswer _move(Map<String, Object?> ticket, String step) {
    final (from, to) = switch (step) {
      'call' => ({'waiting', 'skipped'}, 'in_consultation'),
      'finish' => ({'in_consultation'}, 'done'),
      _ => ({'waiting', 'in_consultation'}, 'skipped'),
    };
    if (!from.contains(ticket['status'])) return _problem(409, 'queue.invalid_step');
    if (step == 'call' && _line(ticket['doctorId']).any((t) => t['status'] == 'in_consultation')) return _problem(409, 'queue.busy');
    ticket['status'] = to;
    if (step == 'finish') _booking.complete(ticket['appointmentId']);
    _changed();
    return (200, null);
  }

  void _changed() => _live.send(LiveHub.queue, 'QueueUpdated', const {});
}
