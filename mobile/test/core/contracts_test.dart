import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/booking_dtos.dart';
import 'package:nabd_mobile/core/contracts/care_dtos.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/json.dart';
import 'package:nabd_mobile/core/contracts/message_dtos.dart';

const _at = '2026-12-24T10:00:00Z';
const _file = {'id': 'f1', 'fileName': 'a.png', 'contentType': 'image/png', 'sizeBytes': 12};
const _line = {
  'id': 'm1',
  'clientMessageId': null,
  'role': 'assistant',
  'kind': 'out_of_scope',
  'text': 'x',
  'attachment': _file,
  'sentAt': _at,
};

void main() {
  test('the seven statuses have the server names', () {
    expect(ConversationStatus.values.map((s) => s.wire), [
      'in_progress',
      'pending_doctor_review',
      'confirmed',
      'edited',
      'appointment_required',
      'appointment_pending',
      'appointment_confirmed',
    ]);
    expect(() => parseWire(ConversationStatus.values, 'rejected'), throwsFormatException);
  });

  test('times without an offset are UTC', () {
    for (final raw in ['2026-12-24T10:00:00Z', '2026-12-24T10:00:00', '2026-12-24T12:00:00+02:00', '2026-12-24T10:00:00.0000000Z']) {
      expect(parseUtc(raw), DateTime.utc(2026, 12, 24, 10), reason: raw);
    }
  });

  test('an empty translation falls back to the other language', () {
    expect(const LocalizedText(en: 'ENT', ar: ' ').of('ar'), 'ENT');
  });

  test('conversation and review', () {
    final sent = SentMessageDto.fromJson({
      'aiAvailable': true,
      'conversation': {
        'id': 'c1',
        'specialtyKey': 'ent',
        'specialtyNameEn': 'ENT',
        'specialtyNameAr': 'أنف',
        'language': 'ar',
        'status': 'pending_doctor_review',
        'isEmergency': true,
        'hasAssessment': false,
        'lastActivityAt': _at,
        'endedAt': null,
        'responseForPatient': null,
        'messages': [_line],
      },
    });
    expect(sent.conversation.status, ConversationStatus.pendingDoctorReview);
    expect(sent.conversation.messages.single.kind, MessageKind.outOfScope);

    final review = ReviewDto.fromJson({
      'conversationId': 'c1',
      'patientId': 'p1',
      'patientNameEn': 'M',
      'patientNameAr': 'م',
      'specialtyKey': 'ent',
      'specialtyNameEn': 'ENT',
      'specialtyNameAr': 'أنف',
      'status': 'appointment_required',
      'urgency': 'urgent',
      'isEmergency': false,
      'endedAt': _at,
      'hasAiSummary': true,
      'summary': 's',
      'assessment': 'a',
      'aiResponse': 'r',
      'symptoms': ['x'],
      'medicalHistory': <String>[],
      'answers': <String>[],
      'measurements': <String>[],
      'recommendations': <String>[],
      'warningSigns': <String>[],
      'editedResponse': null,
      'decision': {'action': 'request_patient_appointment', 'doctorId': 'd1', 'at': _at, 'reason': 'see'},
      'appointmentId': null,
      'acknowledgedAt': null,
      'rowVersion': 'AAA=',
      'messages': [_line],
      'sources': [
        {'fileName': 'moh.pdf', 'excerpt': 'e'},
      ],
    });
    expect(review.decision!.action, ReviewAction.requestAppointment);
    expect(review.sources.single.fileName, 'moh.pdf');
  });

  test('booking and payment', () {
    expect(SlotDto.fromJson({'startsAt': _at, 'endsAt': _at, 'branchId': 'b1', 'available': true}).startsAt.isUtc, isTrue);
    final appointment = AppointmentDto.fromJson({
      'id': 'a1',
      'patientId': 'p1',
      'patientNameEn': 'M',
      'patientNameAr': 'م',
      'doctorId': 'd1',
      'doctorNameEn': 'D',
      'doctorNameAr': 'د',
      'specialtyKey': 'ent',
      'branchId': 'b1',
      'branchNameEn': 'B',
      'branchNameAr': 'ف',
      'startsAt': _at,
      'endsAt': _at,
      'status': 'no_show',
      'fee': 300,
      'currency': 'EGP',
      'holdExpiresAt': null,
      'conversationId': null,
    });
    expect((appointment.status, appointment.fee), (AppointmentStatus.noShow, 300.0));
    final payment = PaymentDto.fromJson({
      'id': 'y1',
      'appointmentId': 'a1',
      'amount': 300.5,
      'currency': 'EGP',
      'method': 'wallet',
      'status': 'pending',
      'needsRefund': false,
      'paidAt': null,
      'appointmentStatus': 'held',
    });
    expect(payment.status, PaymentStatus.pending);
    expect(CheckoutDto.fromJson({'paymentId': null, 'checkoutUrl': null, 'appointmentStatus': 'confirmed'}).checkoutUrl, isNull);
  });

  test('messages', () {
    final thread = MessageThreadDto.fromJson({
      'patientId': 'p1',
      'doctorId': 'd1',
      'patientNameEn': 'M',
      'patientNameAr': 'م',
      'doctorNameEn': 'D',
      'doctorNameAr': 'د',
      'lastMessageAt': _at,
      'unread': 2,
      'lastMessage': {'text': 'hi', 'isFromDoctor': true, 'attachment': null},
    });
    expect(thread.lastMessage!.isFromDoctor, isTrue);
    final message = DirectMessageDto.fromJson({
      'id': 'm1',
      'patientId': 'p1',
      'doctorId': 'd1',
      'isFromDoctor': false,
      'text': '',
      'attachment': _file,
      'sentAt': _at,
      'deliveredAt': _at,
      'readAt': null,
      'status': 'delivered',
    });
    expect(message.status, MessageStatus.delivered);
  });
}
