import 'enums.dart';
import 'json.dart';

/// `GET /doctors/{id}/slots?branchId=&date=`. The date is a day at the clinic, the times are UTC.
class SlotDto {
  SlotDto.fromJson(Json j)
    : startsAt = j.utc('startsAt'),
      endsAt = j.utc('endsAt'),
      branchId = j.read('branchId'),
      available = j.read('available');

  final DateTime startsAt;
  final DateTime endsAt;
  final String branchId;
  final bool available;
}

class AppointmentDto {
  AppointmentDto.fromJson(Json j)
    : id = j.read('id'),
      patientId = j.read('patientId'),
      patientName = j.text('patientName'),
      doctorId = j.read('doctorId'),
      doctorName = j.text('doctorName'),
      specialtyKey = j.read('specialtyKey'),
      branchId = j.read('branchId'),
      branchName = j.text('branchName'),
      startsAt = j.utc('startsAt'),
      endsAt = j.utc('endsAt'),
      status = parseWire(AppointmentStatus.values, j.read('status')),
      fee = j.decimal('fee'),
      currency = j.read('currency'),
      holdExpiresAt = j.utcOrNull('holdExpiresAt'),
      conversationId = j.read('conversationId');

  final String id;
  final String patientId;
  final LocalizedText patientName;
  final String doctorId;
  final LocalizedText doctorName;
  final String specialtyKey;
  final String branchId;
  final LocalizedText branchName;
  final DateTime startsAt;
  final DateTime endsAt;
  final AppointmentStatus status;
  final double fee;
  final String currency;
  final DateTime? holdExpiresAt;

  /// Set when the booking answers a doctor's appointment request.
  final String? conversationId;
}

/// The answer to `POST /payments/checkout`. A free visit has no payment and no address.
class CheckoutDto {
  CheckoutDto.fromJson(Json j)
    : paymentId = j.read('paymentId'),
      checkoutUrl = j.read('checkoutUrl'),
      appointmentStatus = parseWire(AppointmentStatus.values, j.read('appointmentStatus'));

  final String? paymentId;
  final String? checkoutUrl;
  final AppointmentStatus appointmentStatus;
}

/// `GET /payments/{id}`: the only proof of payment. The Paymob return address proves nothing.
class PaymentDto {
  PaymentDto.fromJson(Json j)
    : id = j.read('id'),
      appointmentId = j.read('appointmentId'),
      amount = j.decimal('amount'),
      currency = j.read('currency'),
      method = parseWire(PaymentMethod.values, j.read('method')),
      status = parseWire(PaymentStatus.values, j.read('status')),
      needsRefund = j.read('needsRefund'),
      paidAt = j.utcOrNull('paidAt'),
      appointmentStatus = parseWire(AppointmentStatus.values, j.read('appointmentStatus'));

  final String id;
  final String appointmentId;
  final double amount;
  final String currency;
  final PaymentMethod method;
  final PaymentStatus status;
  final bool needsRefund;
  final DateTime? paidAt;
  final AppointmentStatus appointmentStatus;
}
