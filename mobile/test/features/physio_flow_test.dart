import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/physio_dtos.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/physio/data/physio_repository.dart';
import 'package:nabd_mobile/features/physio/presentation/exercise_page.dart';
import 'package:nabd_mobile/features/physio/presentation/patient_physio_page.dart';
import 'package:nabd_mobile/features/physio/presentation/tracking_page.dart';

import '../harness.dart';
import '../support.dart';
import 'booking_flow_test.dart' show choose, openAppointments, pick, reserve, wait;
import 'review_flow_test.dart' show backHome, signInAs, signOut;

const title = 'Smart Physical Therapy';

/// Books and pays a visit on demo data, through the screens.
Future<void> book(WidgetTester tester, {bool en = true, String specialty = 'Physical Therapy'}) async {
  await tap(tester, find.byType(FloatingActionButton));
  await pick(tester, 0, specialty);
  await pick(tester, 1, en ? 'Nasr City' : 'مدينة نصر');
  await reserve(tester, button: en ? 'Reserve this time' : 'احجز هذا الوقت');
  await tap(tester, find.byType(FilledButton));
  if (find.byType(TextField).evaluate().isNotEmpty) {
    await tester.enterText(find.byType(TextField), '01000000000');
    await tester.pump();
    await choose(tester, en ? 'Save and pay' : 'حفظ ودفع');
  }
  await choose(tester, en ? 'Simulate successful payment' : 'محاكاة دفع ناجح');
  await tap(tester, find.text(en ? 'My appointments' : 'مواعيدي'));
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('only a physical therapy booking opens it, and cancelling closes it', (tester) async {
    await openAppointments(tester);
    expect(find.text(title), findsNothing);
    await book(tester, specialty: 'ENT');
    expect(find.text('Appointment confirmed'), findsOneWidget);
    expect(find.text(title), findsNothing);

    await tap(tester, find.widgetWithText(TextButton, 'Cancel appointment'));
    await tap(tester, find.widgetWithText(FilledButton, 'Cancel appointment'));
    await book(tester);
    expect(find.text(title), findsOneWidget);
    await backHome(tester);
    expect(find.text(title), findsNothing, reason: 'never on the general home page');

    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    await tap(tester, find.widgetWithText(TextButton, 'Cancel appointment').first);
    await tap(tester, find.widgetWithText(FilledButton, 'Cancel appointment'));
    expect(find.text(title), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/patient/physio');
    await settle(tester);
    expect(find.byType(PatientPhysioPage), findsNothing);
  });

  testWidgets('a doctor of another specialty sees nothing of it', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'sara@nabd.test');
    expect(find.text(title), findsNothing);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/doctor/physio');
    await settle(tester);
    expect(find.text(title), findsNothing);
  });

  testWidgets('a session goes from the camera to the therapist and back', (tester) async {
    await openAppointments(tester);
    await book(tester);
    await tap(tester, find.text(title));
    await tap(tester, find.text('Shoulder raise'));
    await tester.ensureVisible(find.text('Start with the camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start with the camera'));
    await wait(tester, 2);
    expect(find.text('Sample motion, not your camera'), findsOneWidget);
    // Two sets of three. In the sample, every third rep is short.
    await wait(tester, 14);
    expect(find.text('All sets done. Well done!'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
    await tester.tap(find.text('Finish'));
    await settle(tester);
    expect(find.byType(TrackingPage), findsNothing);
    expect(find.text('The camera counted 6 reps, 4 with good form.'), findsOneWidget);

    final save = find.widgetWithText(FilledButton, 'Save session');
    await tester.scrollUntilVisible(save, 200, scrollable: find.byType(Scrollable).first);
    expect(tester.widget<FilledButton>(save).onPressed, isNull, reason: 'the pain level is asked, not assumed');
    await tap(tester, find.widgetWithText(ChoiceChip, '8'));
    expect(find.textContaining('strong pain'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, '2'));
    await tap(tester, save);
    await tester.scrollUntilVisible(find.text('Awaiting review'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Good form in 67% of reps'), findsOneWidget);
    await backHome(tester);
    await signOut(tester);

    await signInAs(tester, 'mariam@nabd.test');
    await tester.scrollUntilVisible(find.text(title), 100, scrollable: find.byType(Scrollable).first);
    expect(find.text('2 sessions to review'), findsOneWidget);
    await tap(tester, find.text(title));
    expect(find.textContaining('Sara Atef'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Raise a little higher');
    await tap(tester, find.text('Confirm reviewed').first);

    await tap(tester, find.byType(FloatingActionButton));
    await pick(tester, 0, 'Sara Atef');
    await pick(tester, 1, 'Knee extension');
    await tap(tester, find.widgetWithText(FilledButton, 'Prescribe'));
    await backHome(tester);
    await signOut(tester);

    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    await tap(tester, find.text(title));
    expect(find.text('Knee extension'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Raise a little higher'), 200, scrollable: find.byType(Scrollable).first);
  });

  testWidgets('leaving the app releases the camera, and coming back continues the count', (tester) async {
    await openAppointments(tester);
    await book(tester);
    await tap(tester, find.text(title));
    await tap(tester, find.text('Squat'));
    await tester.ensureVisible(find.text('Start with the camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start with the camera'));
    await wait(tester, 4);
    expect(find.text('1/10'), findsOneWidget);
    for (final state in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await wait(tester, 5);
    for (final state in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('1/10'), findsOneWidget);
    await wait(tester, 5);
    expect(find.text('1/10'), findsNothing);
    // Back keeps the reps, as Finish does.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(ExercisePage), findsOneWidget);
    expect(find.textContaining('The camera counted'), findsOneWidget);
  });

  for (final en in [true, false]) {
    for (final dark in [true, false]) {
      testWidgets('it fits a small phone with large text (${en ? 'en' : 'ar'}, ${dark ? 'dark' : 'light'})', (tester) async {
        await openAppointments(tester, language: en ? 'en' : 'ar', dark: dark, scale: 1.5);
        await book(tester, en: en, specialty: en ? 'Physical Therapy' : 'العلاج الطبيعي');
        await tap(tester, find.byIcon(Icons.accessibility_new));
        await tap(tester, find.byIcon(Icons.fitness_center).first);
        await tester.scrollUntilVisible(find.byIcon(Icons.videocam_outlined), 100, scrollable: find.byType(Scrollable).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.videocam_outlined));
        await wait(tester, 7);
        await tester.tap(find.byType(FilledButton));
        await settle(tester);
        await tester.scrollUntilVisible(find.widgetWithText(ChoiceChip, '10'), 200, scrollable: find.byType(Scrollable).first);
        await tap(tester, find.widgetWithText(ChoiceChip, '10'));
        await backHome(tester);
        await signOut(tester);
        await signInAs(tester, 'mariam@nabd.test');
        await tester.scrollUntilVisible(find.byIcon(Icons.accessibility_new), 100, scrollable: find.byType(Scrollable).first);
        await tap(tester, find.byIcon(Icons.accessibility_new));
        await tap(tester, find.text(en ? 'Exercises' : 'التمارين'));
        await tap(tester, find.byType(FloatingActionButton));
        expect(find.byType(DropdownButtonFormField<ExerciseDto>), findsOneWidget);
      });
    }
  }

  group('PhysioRepository', () {
    late FakeServer server;
    late SessionManager session;
    late PhysioRepository physio;

    setUp(() async {
      server = FakeServer((_) async => reply(200, {}));
      final store = await memoryStore();
      session = SessionManager(store);
      final api = createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, session, adapter: server);
      await session.start(SessionDto.fromJson(sessionJson('t', DateTime.now().add(const Duration(minutes: 15)))));
      physio = PhysioRepository(api, session);
    });
    tearDown(() => physio.dispose());

    test('a camera session sends angles only', () async {
      const rep = RepMeasurement(repNumber: 1, joint: 'right_knee', angle: 72.4, isCorrect: true, feedback: 'good');
      await physio.log(
        prescriptionId: 'p1',
        setsDone: 1,
        repsDone: 1,
        painLevel: 2,
        engine: TrackingEngine.mediaPipePose,
        measurements: [rep],
      );
      expect(server.requests.single.data, {
        'prescriptionId': 'p1',
        'engine': 'media_pipe_pose',
        'setsDone': 1,
        'repsDone': 1,
        'painLevel': 2,
        'measurements': [
          {'repNumber': 1, 'joint': 'right_knee', 'angle': 72.4, 'isCorrect': true, 'feedback': 'good'},
        ],
      });
    });

    test('access follows the server, and being offline does not change it', () async {
      server.answer = (_) async => reply(200, {...userJson, 'canUsePhysicalTherapy': true});
      await physio.refreshAccess();
      expect(session.user.value!.canUsePhysicalTherapy, isTrue);
      server.answer = (_) async => reply(503);
      await physio.refreshAccess();
      expect(session.user.value!.canUsePhysicalTherapy, isTrue);
      // An answer for a user who has left is ignored.
      server.answer = (_) async => reply(200, {...userJson, 'id': 'someone-else', 'canUsePhysicalTherapy': false});
      await physio.refreshAccess();
      expect(session.user.value!.id, userJson['id']);
    });

    test('patients come page by page', () async {
      server.answer = (r) async {
        final page = r.queryParameters['page'] as int;
        return reply(200, {
          'items': [
            for (var i = 0; i < (page == 1 ? 50 : 3); i++) {'id': '$page-$i', 'nameEn': 'N', 'nameAr': 'N'},
          ],
          'total': 53,
        });
      };
      expect(await physio.patients(), hasLength(53));
      expect(server.requests, hasLength(2));
    });

    test('a refusal is explained', () async {
      server.answer = (_) async => reply(403, {'status': 403, 'code': 'physio.no_booking'});
      await expectLater(physio.sessions(), throwsA(isA<ApiFailure>().having((e) => e.code, 'code', 'physio.no_booking')));
    });
  });
}
