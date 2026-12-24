import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/money.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/booking/data/booking_repository.dart';
import 'package:nabd_mobile/features/booking/presentation/checkout_view.dart';
import 'package:nabd_mobile/features/booking/presentation/pay_page.dart';
import 'package:nabd_mobile/features/booking/presentation/payment_cubit.dart';

import '../support.dart';

const paymentId = '019b4f00-0000-7000-8000-0000000000AB';

Map<String, Object?> paymentJson(String status, {String appointmentStatus = 'held'}) => {
  'id': paymentId,
  'appointmentId': 'a1',
  'amount': 400,
  'currency': 'EGP',
  'method': 'card',
  'status': status,
  'needsRefund': false,
  'paidAt': null,
  'appointmentStatus': appointmentStatus,
};

Map<String, Object?> visitJson() => {
  'id': 'a1',
  'patientId': 'p1',
  'patientNameEn': 'P',
  'patientNameAr': 'P',
  'doctorId': 'd1',
  'doctorNameEn': 'D',
  'doctorNameAr': 'D',
  'specialtyKey': 'ent',
  'branchId': 'b1',
  'branchNameEn': 'B',
  'branchNameAr': 'B',
  'startsAt': '2027-07-05T07:00:00Z',
  'endsAt': '2027-07-05T07:30:00Z',
  'status': 'held',
  'fee': 400,
  'currency': 'EGP',
  'holdExpiresAt': '2027-07-01T10:10:00Z',
  'conversationId': 'c1',
};

void main() {
  late FakeServer server;
  late BookingRepository booking;

  setUp(() async {
    server = FakeServer((_) async => reply(200, visitJson()));
    final store = await memoryStore();
    booking = BookingRepository(
      createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, SessionManager(store), adapter: server),
    );
  });
  tearDown(() => booking.dispose());

  test('a reservation sends UTC, whatever the phone’s time zone, and the conversation it answers', () async {
    await booking.hold(
      doctorId: 'd1',
      specialtyKey: 'ent',
      branchId: 'b1',
      startsAt: DateTime.utc(2027, 7, 5, 7).toLocal(),
      conversationId: 'c1',
    );
    expect(server.requests.single.path, '/appointments/hold');
    expect(server.requests.single.data, {
      'doctorId': 'd1',
      'specialtyKey': 'ent',
      'branchId': 'b1',
      'startsAt': '2027-07-05T07:00:00.000Z',
      'conversationId': 'c1',
    });
  });

  test('saving a phone number keeps the rest of the profile', () async {
    final profile = {
      'nameEn': 'Mona',
      'nameAr': 'منى',
      'dateOfBirth': '1990-01-01',
      'area': 'Maadi',
      'bloodType': 'A+',
      'allergies': ['Penicillin'],
      'chronic': ['Asthma'],
    };
    server.answer = (_) async => reply(200, {...profile, 'id': 'p1', 'phone': null, 'gender': 'female', 'insurance': null});
    await booking.savePhone('01000000000');
    expect(server.requests.last.method, 'PUT');
    expect(server.requests.last.data, {...profile, 'phone': '01000000000'});
  });

  group('payment', () {
    PaymentCubit open() {
      final cubit = PaymentCubit(booking, paymentId, every: const Duration(milliseconds: 20));
      addTearDown(cubit.close);
      return cubit;
    }

    test('it asks until the server has a result, then stops', () async {
      var asked = 0;
      server.answer = (_) async => reply(200, ++asked < 3 ? paymentJson('pending') : paymentJson('paid', appointmentStatus: 'confirmed'));
      final state = await open().stream.firstWhere((s) => s.payment?.status == PaymentStatus.paid);
      expect(state.payment!.appointmentStatus, AppointmentStatus.confirmed);
      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(asked, 3);
    });

    test('losing the connection is not a result', () async {
      var asked = 0;
      server.answer = (_) async => ++asked < 3 ? reply(503) : reply(200, paymentJson('failed'));
      final cubit = open();
      await cubit.stream.firstWhere((s) => s.failure != null);
      expect(cubit.state.payment, isNull);
      await cubit.stream.firstWhere((s) => s.payment?.status == PaymentStatus.failed);
    });
  });

  test('only Paymob’s way back for this very payment closes the page', () {
    const reference = 'nabd-019b4f000000700080000000000000ab';
    bool closes(String url) => isPaymentReturn(Uri.parse(url), paymentId);
    // Also when it says the payment failed: the server decides, not the address.
    expect(closes('https://nabd.example/payment-return?success=false&merchant_order_id=$reference'), isTrue);
    expect(closes('https://nabd.example/payment-return?success=true&merchant_order_id=nabd-other'), isFalse);
    expect(closes('https://nabd.example/payment-return?success=true'), isFalse);
    expect(closes('https://accept.paymob.com/post_pay?merchant_order_id=$reference'), isFalse);
    expect(closes('https://notpaymob.com/?merchant_order_id=$reference'), isTrue);
  });

  test('the payment page opens https only', () {
    expect(mayOpen(Uri.parse('https://bank.example/3ds')), isTrue);
    for (final url in ['http://bank.example', 'intent://pay', 'file:///sdcard', 'javascript:alert(1)']) {
      expect(mayOpen(Uri.parse(url)), isFalse, reason: url);
    }
  });

  test('phone numbers and prices follow the server’s rules', () {
    expect(['01000000000', '+20 100 000 0000', '123', 'abc'].map(isPhone), [true, true, false, false]);
    expect([money(400, 'EGP', 'en'), money(1250.5, 'EGP', 'ar')], ['400 EGP', '1,250.50 ج.م']);
  });
}
