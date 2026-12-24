import 'package:flutter/foundation.dart';

import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/enums.dart';
import '../../../core/contracts/json.dart';
import '../../../core/network/api_client.dart';

/// Visits and their payment. All times are UTC; days are the clinic's own calendar days.
class BookingRepository {
  BookingRepository(this._api);

  final ApiClient _api;
  final _changes = ValueNotifier(0);

  /// Changes whenever a visit did.
  Listenable get changes => _changes;

  /// Something changed on the server, such as a payment that arrived. Screens read it again.
  void refresh() => _changes.value++;

  /// Days with a free time, like `2026-12-24`, up to 60 days ahead.
  Future<List<String>> dates(String doctorId, String branchId) =>
      _api.get('/doctors/$doctorId/dates', (j) => List<String>.from(j as List), query: {'branchId': branchId});

  Future<List<SlotDto>> slots(String doctorId, String branchId, String date) =>
      _api.get('/doctors/$doctorId/slots', (j) => parseList(j, SlotDto.fromJson), query: {'branchId': branchId, 'date': date});

  /// Reserves a time for ten minutes. A new one releases the patient's last one.
  /// With [conversationId], it answers a doctor's request, and that conversation becomes `appointment_pending`.
  Future<AppointmentDto> hold({
    required String doctorId,
    required String specialtyKey,
    required String branchId,
    required DateTime startsAt,
    String? conversationId,
  }) async => _changed(
    await _api.post(
      '/appointments/hold',
      _appointment,
      body: {
        'doctorId': doctorId,
        'specialtyKey': specialtyKey,
        'branchId': branchId,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'conversationId': conversationId,
      },
    ),
  );

  /// Confirmed and finished visits, and the current reservation.
  Future<List<AppointmentDto>> mine() => _api.get('/appointments/mine', (j) => parseList(j, AppointmentDto.fromJson));

  Future<AppointmentDto> get(String id) => _api.get('/appointments/$id', _appointment);

  Future<AppointmentDto> move(AppointmentDto visit, DateTime startsAt) async => _changed(
    await _api.post(
      '/appointments/${visit.id}/reschedule',
      _appointment,
      body: {'branchId': visit.branchId, 'startsAt': startsAt.toUtc().toIso8601String()},
    ),
  );

  Future<AppointmentDto> cancel(String id) async =>
      _changed(await _api.post('/appointments/$id/cancel', _appointment, body: {'reason': null}));

  Future<List<PaymentMethod>> methods() =>
      _api.get('/payments/methods', (j) => [for (final m in j as List) parseWire(PaymentMethod.values, m as String)]);

  /// Starts one payment. Each call starts another, so keep the answer and open the same address again.
  Future<CheckoutDto> checkout(String appointmentId, PaymentMethod method) async => _changed(
    await _api.post(
      '/payments/checkout',
      (j) => CheckoutDto.fromJson(j as Json),
      body: {'appointmentId': appointmentId, 'method': method.wire},
      // The server asks Paymob meanwhile.
      timeout: const Duration(seconds: 60),
    ),
  );

  /// The only proof of a payment. The server sets it after checking Paymob's signature.
  Future<PaymentDto> payment(String id) async {
    final payment = await _api.get('/payments/$id', (j) => PaymentDto.fromJson(j as Json));
    return payment.status == PaymentStatus.pending ? payment : _changed(payment);
  }

  /// Changes only the phone number. The server replaces the whole profile, so the rest is sent back as it was.
  Future<void> savePhone(String phone) async {
    final profile = await _api.get('/profile', (j) => j as Json);
    await _api.put(
      '/profile',
      noBody,
      body: {
        for (final key in ['nameEn', 'nameAr', 'dateOfBirth', 'area', 'bloodType', 'allergies', 'chronic']) key: profile[key],
        'phone': phone,
      },
    );
  }

  void dispose() => _changes.dispose();

  static AppointmentDto _appointment(dynamic j) => AppointmentDto.fromJson(j as Json);

  T _changed<T>(T value) {
    _changes.value++;
    return value;
  }
}
