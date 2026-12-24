import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/notification_dtos.dart';
import 'package:nabd_mobile/core/contracts/queue_dtos.dart';
import 'package:nabd_mobile/features/notifications/presentation/notifications_page.dart';

NotificationDto notification(String kind, {String? conversationId}) => NotificationDto.fromJson({
  'id': 'n1',
  'kind': kind,
  'bodyEn': 'Text',
  'bodyAr': 'نص',
  'conversationId': conversationId,
  'appointmentId': null,
  'createdAt': '2026-12-24T10:00:00Z',
  'isRead': false,
});

void main() {
  test('a ticket is read as the server sends it', () {
    final ticket = MyTicketDto.fromJson({
      'id': 't1',
      'number': 4,
      'status': 'in_consultation',
      'ahead': 0,
      'servingNumber': null,
      'appointmentId': 'a1',
      'doctorId': 'd1',
      'doctorNameEn': 'Dr. Sara Nabil',
      'doctorNameAr': 'د. سارة نبيل',
      'branchId': 'b1',
    });
    expect((ticket.number, ticket.status, ticket.servingNumber), (4, QueueStatus.inConsultation, null));
  });

  test('every kind of notification is read, and leads to a page the app has', () {
    String? patient(String kind) => pathOf(notification(kind, conversationId: 'c1'), isDoctor: false);
    String? doctor(String kind) => pathOf(notification(kind, conversationId: 'c1'), isDoctor: true);
    expect(patient('conversation_reviewed'), '/patient/triage/c1');
    expect(patient('appointment_requested'), '/patient/triage/c1');
    // It also names the conversation that asked for the visit, but it is about the visit.
    expect(patient('appointment_updated'), '/patient/appointments');
    expect(patient('payment_updated'), '/patient/appointments');
    expect(patient('direct_message'), '/patient/messages');
    expect(patient('physio_updated'), '/patient/physio');
    expect(patient('record_updated'), '/patient/records');
    expect(doctor('emergency_alert'), '/doctor/reviews/c1');
    expect(doctor('direct_message'), '/doctor/messages');
    expect(doctor('appointment_updated'), isNull);
    expect(pathOf(notification('emergency_alert'), isDoctor: true), isNull);
  });
}
