import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/review/data/review_repository.dart';
import 'package:nabd_mobile/features/review/presentation/review_cubit.dart';

import '../support.dart';

Map<String, Object?> reviewJson({String status = 'pending_doctor_review', String version = 'AAAAAAAAB9E='}) => {
  'conversationId': 'c1',
  'patientId': 'p1',
  'patientNameEn': 'Mona Adel',
  'patientNameAr': 'منى عادل',
  'specialtyKey': 'ent',
  'specialtyNameEn': 'ENT',
  'specialtyNameAr': 'الأنف',
  'status': status,
  'urgency': 'urgent',
  'isEmergency': false,
  'endedAt': '2027-01-04T09:00:00Z',
  'hasAiSummary': true,
  'summary': 'Summary',
  'assessment': 'Assessment',
  'aiResponse': 'Rest.',
  for (final list in ['symptoms', 'medicalHistory', 'answers', 'measurements', 'recommendations', 'warningSigns']) list: <String>[],
  'editedResponse': null,
  'decision': null,
  'appointmentId': null,
  'acknowledgedAt': null,
  'rowVersion': version,
  'messages': <Object>[],
  'sources': <Object>[],
};

void main() {
  late FakeServer server;
  late ReviewRepository reviews;

  setUp(() async {
    server = FakeServer((_) async => reply(200, reviewJson()));
    final store = await memoryStore();
    reviews = ReviewRepository(
      createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, SessionManager(store), adapter: server),
    );
  });
  tearDown(() => reviews.dispose());

  test('the filter is sent by its server name, and left out for all', () async {
    server.answer = (_) async => reply(200, [reviewJson()]);
    for (final status in ConversationStatus.values) {
      await reviews.list(status);
      expect(server.requests.last.queryParameters, {'status': status.wire});
    }
    await reviews.list();
    expect(server.requests.last.queryParameters, isEmpty);
  });

  test('each decision has its own address and body, with the version the doctor saw', () async {
    var changes = 0;
    reviews.changes.addListener(() => changes++);
    for (final (action, path, body) in [
      (ReviewAction.confirm, 'confirm', {'rowVersion': 'v'}),
      (ReviewAction.edit, 'edit', {'rowVersion': 'v', 'response': 'text'}),
      (ReviewAction.requestAppointment, 'request-appointment', {'rowVersion': 'v', 'reason': 'text'}),
    ]) {
      await reviews.decide('c1', 'v', action, text: action == ReviewAction.confirm ? null : 'text');
      expect(server.requests.last.path, '/reviews/c1/$path');
      expect(server.requests.last.data, body);
    }
    expect(changes, 3);
  });

  test('a stale review is read again before the doctor may try once more', () async {
    final cubit = ReviewCubit(reviews, 'c1');
    addTearDown(cubit.close);
    await cubit.stream.first;
    server.answer = (r) async => r.method == 'POST' ? reply(409, {'code': 'review.stale'}) : reply(200, reviewJson(version: 'new'));
    await expectLater(cubit.decide(ReviewAction.confirm), throwsA(isA<ApiFailure>().having((e) => e.code, 'code', 'review.stale')));
    expect(server.requests.where((r) => r.method == 'POST'), hasLength(1));

    server.answer = (_) async => reply(200, reviewJson(status: 'confirmed', version: 'newer'));
    await cubit.decide(ReviewAction.confirm);
    expect((server.requests.last.data as Map)['rowVersion'], 'new');
    expect(cubit.state.review!.status, ConversationStatus.confirmed);
  });
}
