import 'package:intl/intl.dart';

import '../../live/live_service.dart';
import '../../time/clinic_time.dart';
import 'demo_care.dart';
import 'demo_messages.dart';
import 'demo_notifications.dart';

/// Demo visits and payments, with the server's rules that matter on screen.
class DemoBooking {
  DemoBooking(this._conversations, this._notifications, this._live);

  final List<Map<String, Object?>> _conversations;
  final DemoNotifications _notifications;
  final DemoLive _live;
  final _appointments = <Map<String, Object?>>[];
  final _payments = <Map<String, Object?>>[];
  final _clock = ClinicTime('Africa/Cairo');
  int _next = 7000;

  /// By patient id. They start without a phone number, as new accounts do.
  final _profiles = <Object?, Map<String, Object?>>{};

  Map<String, Object?> profileOf(Object? patientId) => _profiles[patientId] ??= {
    'dateOfBirth': '1990-01-01',
    'gender': 'female',
    'phone': null,
    'area': null,
    'bloodType': null,
    'allergies': <String>[],
    'chronic': <String>[],
    'otherHistory': <String>[],
    'insurance': patientId == '00000000-0000-0000-0000-000000000201'
        ? {
            'providerEn': 'Demo Insurance',
            'providerAr': 'تأمين تجريبي',
            'policyNumber': 'DEMO-1001',
            'coveragePercent': 80,
            'validUntil': '${DateTime.now().year + 1}-06-30',
          }
        : null,
  };

  static const _branches = [
    {
      'id': 'b1',
      'nameEn': 'Nasr City',
      'nameAr': 'مدينة نصر',
      'addressEn': 'Nasr City, Cairo',
      'addressAr': 'مدينة نصر، القاهرة',
      'phone': '0220000001',
      'isActive': true,
    },
    {
      'id': 'b2',
      'nameEn': 'Maadi',
      'nameAr': 'المعادي',
      'addressEn': 'Maadi, Cairo',
      'addressAr': 'المعادي، القاهرة',
      'phone': '0220000002',
      'isActive': true,
    },
  ];

  /// Visits that let a patient and a doctor write to each other.
  Iterable<Map<String, Object?>> get booked => _appointments.where((a) => a['status'] == 'confirmed');

  /// A confirmed visit of the demo patient with Dr. Sara in half an hour, but never tomorrow.
  void addVisitToday() {
    final now = DateTime.now().toUtc();
    final soon = now.add(const Duration(minutes: 30));
    final start = _clock.dayKey(soon) == _clock.dayKey(now) ? soon : now;
    final doctor = DemoCare.demoDoctors('internal_medicine').first;
    _hold(
      {
        'doctorId': doctor['id'],
        'specialtyKey': 'internal_medicine',
        'branchId': 'b1',
        'startsAt': DateTime.utc(start.year, start.month, start.day, start.hour, start.minute).toIso8601String(),
      },
      const {'patientId': '00000000-0000-0000-0000-000000000201', 'nameEn': 'Sara Atef', 'nameAr': 'ساره عاطف'},
    );
    _setStatus(_appointments.last, 'confirmed');
  }

  /// The doctor finished the visit.
  void complete(Object? id) {
    final visit = booked.where((a) => a['id'] == id).firstOrNull;
    if (visit == null) return;
    visit['status'] = 'completed';
    _live.send(LiveHub.notifications, 'AppointmentUpdated', {'appointmentId': id, 'status': 'completed'});
  }

  void _notify(Map<String, Object?> visit, String en, String ar) {
    final when = DateFormat('yyyy-MM-dd HH:mm', 'en').format(_clock.toClinic(DateTime.parse('${visit['startsAt']}')));
    for (final to in [visit['patientId'], visit['doctorId']]) {
      _notifications.add('$to', 'appointment_updated', '$en $when.', '$ar $when.', appointmentId: visit['id']);
    }
  }

  static DemoAnswer _problem(int status, String code) => (status, {'status': status, 'code': code});

  String _id() => '00000000-0000-0000-0002-${'${_next++}'.padLeft(12, '0')}';

  /// What anyone may read.
  DemoAnswer? open(String method, List<String> path, Map<String, dynamic> query) => switch ((method, path)) {
    ('GET', ['branches']) => (200, _branches),
    ('GET', ['doctors', final id, 'dates']) => (200, _dates(id, query['branchId'] as String)),
    ('GET', ['doctors', final id, 'slots']) => (200, _slots(id, query['branchId'] as String, query['date'] as String)),
    _ => null,
  };

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, Map<String, Object?> user) {
    final mine = _appointments.where((a) => a['patientId'] == user['patientId']);
    Map<String, Object?>? own(String id) => mine.where((a) => a['id'] == id).firstOrNull;
    switch ((method, path)) {
      case ('GET', ['profile']) || ('PUT', ['profile']):
        final profile = profileOf(user['patientId']);
        if (method == 'PUT') {
          user.addAll({'nameEn': body['nameEn'], 'nameAr': body['nameAr']});
          // Insurance is not the patient's to change.
          for (final key in ['dateOfBirth', 'phone', 'area', 'bloodType', 'allergies', 'chronic']) {
            profile[key] = body[key];
          }
        }
        return (200, {'id': user['patientId'], 'nameEn': user['nameEn'], 'nameAr': user['nameAr'], ...profile});
      case ('POST', ['appointments', 'hold']):
        return _hold(body, user);
      case ('GET', ['appointments', 'mine']):
        return (200, [...mine.where((a) => a['status'] != 'expired')]);
      case ('GET', ['appointments', final id]) when own(id) != null:
        return (200, own(id));
      case ('POST', ['appointments', final id, 'cancel']) when own(id) != null:
        _setStatus(own(id)!, 'cancelled');
        _notify(own(id)!, 'The appointment was cancelled:', 'تم إلغاء الموعد:');
        return (200, own(id));
      case ('POST', ['appointments', final id, 'reschedule']) when own(id) != null:
        final starts = DateTime.parse('${body['startsAt']}');
        own(id)!.addAll({'startsAt': '${body['startsAt']}', 'endsAt': starts.add(const Duration(minutes: 30)).toIso8601String()});
        _notify(own(id)!, 'The appointment was moved to', 'تم نقل الموعد إلى');
        return (200, own(id));
      case ('GET', ['payments', 'methods']):
        return (200, ['card', 'wallet']);
      case ('POST', ['payments', 'checkout']) when own('${body['appointmentId']}') != null:
        return _checkout(own('${body['appointmentId']}')!, '${body['method']}');
      case ('GET', ['payments', final id]):
        final payment = _payments.where((p) => p['id'] == id).firstOrNull;
        if (payment == null) return _problem(404, 'payment.not_found');
        return (200, {...payment, 'appointmentStatus': own('${payment['appointmentId']}')!['status']});
      // Stands in for Paymob's signed message to the server.
      case ('POST', ['demo', 'payments', final id]):
        final payment = _payments.firstWhere((p) => p['id'] == id);
        final isPaid = body['success'] == true;
        payment.addAll({'status': isPaid ? 'paid' : 'failed', 'paidAt': isPaid ? DateTime.now().toUtc().toIso8601String() : null});
        if (isPaid) {
          final visit = own('${payment['appointmentId']}')!;
          _setStatus(visit, 'confirmed');
          _notify(visit, 'The appointment is confirmed:', 'تم تأكيد الموعد:');
        }
        return (204, null);
      default:
        return null;
    }
  }

  List<String> _dates(String doctorId, String branchId) {
    final now = DateTime.now();
    return [
      for (var i = 1; i <= 14; i++)
        if (_clock.dayKey(now.add(Duration(days: i))) case final day when _slots(doctorId, branchId, day).isNotEmpty) day,
    ];
  }

  /// Half hours from the doctor's schedule. 11:00 is always taken.
  List<Map<String, Object?>> _slots(String doctorId, String branchId, String date) {
    final day = DateTime.parse(date);
    final name = const ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'][day.weekday - 1];
    final schedules = DemoCare.demoDoctors().firstWhere((d) => d['id'] == doctorId)['schedules']! as List<Map<String, Object?>>;
    if (!schedules.any((s) => s['day'] == name && s['branchId'] == branchId)) return const [];
    return [
      for (var minute = 600; minute < 1080; minute += 30)
        if (_clock.toUtc(day.year, day.month, day.day, minute ~/ 60, minute % 60) case final start)
          {
            'startsAt': start.toIso8601String(),
            'endsAt': start.add(const Duration(minutes: 30)).toIso8601String(),
            'branchId': branchId,
            'available': minute != 660 && !_isTaken(doctorId, start),
          },
    ];
  }

  bool _isTaken(String doctorId, DateTime start) => _appointments.any(
    (a) =>
        a['doctorId'] == doctorId &&
        DateTime.parse('${a['startsAt']}').isAtSameMomentAs(start) &&
        const {'held', 'confirmed'}.contains(a['status']),
  );

  DemoAnswer _hold(Map<dynamic, dynamic> body, Map<String, Object?> user) {
    for (final a in _appointments.where((a) => a['patientId'] == user['patientId'] && a['status'] == 'held').toList()) {
      _setStatus(a, 'expired');
    }
    final start = DateTime.parse('${body['startsAt']}');
    if (_isTaken('${body['doctorId']}', start)) return _problem(409, 'appointment.slot_taken');
    final doctor = DemoCare.demoDoctors().firstWhere((d) => d['id'] == body['doctorId']);
    final branch = _branches.firstWhere((b) => b['id'] == body['branchId']);
    final appointment = <String, Object?>{
      'id': _id(),
      'patientId': user['patientId'],
      'patientNameEn': user['nameEn'],
      'patientNameAr': user['nameAr'],
      'doctorId': doctor['id'],
      'doctorNameEn': doctor['nameEn'],
      'doctorNameAr': doctor['nameAr'],
      'specialtyKey': body['specialtyKey'],
      'branchId': branch['id'],
      'branchNameEn': branch['nameEn'],
      'branchNameAr': branch['nameAr'],
      'startsAt': start.toIso8601String(),
      'endsAt': start.add(const Duration(minutes: 30)).toIso8601String(),
      'status': 'held',
      'fee': doctor['fee'],
      'currency': doctor['currency'],
      'holdExpiresAt': DateTime.now().toUtc().add(const Duration(minutes: 10)).toIso8601String(),
      'conversationId': body['conversationId'],
    };
    _appointments.add(appointment);
    _setStatus(appointment, 'held');
    return (200, appointment);
  }

  /// Keeps the conversation that asked for the visit in step, as the server does.
  void _setStatus(Map<String, Object?> appointment, String status) {
    appointment['status'] = status;
    if (status != 'held') appointment['holdExpiresAt'] = null;
    final conversation = _conversations.where((c) => c['id'] == appointment['conversationId']).firstOrNull;
    conversation?['status'] = switch (status) {
      'held' => 'appointment_pending',
      'confirmed' => 'appointment_confirmed',
      _ => 'appointment_required',
    };
  }

  DemoAnswer _checkout(Map<String, Object?> appointment, String method) {
    if (appointment['status'] != 'held') return _problem(409, 'appointment.hold_expired');
    if (_profiles[appointment['patientId']]?['phone'] == null) return _problem(409, 'patient.phone_required');
    final payment = <String, Object?>{
      'id': _id(),
      'appointmentId': appointment['id'],
      'amount': appointment['fee'],
      'currency': appointment['currency'],
      'method': method,
      'status': 'pending',
      'needsRefund': false,
      'paidAt': null,
    };
    _payments.add(payment);
    return (200, {'paymentId': payment['id'], 'checkoutUrl': 'https://demo.invalid/pay', 'appointmentStatus': 'held'});
  }
}
