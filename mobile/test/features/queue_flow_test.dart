import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/network/demo/demo_backend.dart';

import '../harness.dart';
import 'review_flow_test.dart' show backHome, openPatientAsDoctor, patientWrites, signInAs, signOut;

/// Opens the home page of [email] on a day with a visit of the demo patient.
Future<void> openToday(WidgetTester tester, String email, {String language = 'en', bool dark = false, double scale = 1}) async {
  await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    demoBackend: DemoBackend(hasVisitToday: true),
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await signInAs(tester, email);
}

/// The demo line moves every six seconds.
Future<void> nextStep(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await settle(tester);
}

/// On the bell, not on the cards that also count.
Finder unread(int count) => find.descendant(
  of: find.ancestor(of: find.byIcon(Icons.notifications_outlined), matching: find.byType(Badge)),
  matching: find.text('$count'),
);

void main() {
  setUpAll(prepareFonts);

  testWidgets('a patient checks in and follows the line until the visit is over', (tester) async {
    await openToday(tester, 'patient@nabd.test');
    expect(find.byIcon(Icons.groups_outlined), findsNothing, reason: 'no ticket yet');
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    await tap(tester, find.text('Check in'));

    expect(find.text('#3'), findsOneWidget);
    expect(find.text('2 patients ahead of you'), findsOneWidget);
    expect(find.text('#1'), findsOneWidget, reason: 'now serving');

    await nextStep(tester);
    expect(find.text('1 patient ahead of you'), findsOneWidget);
    expect(find.text('#2'), findsOneWidget);

    await nextStep(tester);
    expect(find.text('It is your turn. Please enter the clinic.'), findsOneWidget);
    await nextStep(tester);
    expect(find.text('Your visit is complete.'), findsOneWidget);

    await backHome(tester);
    expect(find.textContaining('You are in the queue'), findsNothing);
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    expect(find.text('Check in'), findsNothing, reason: 'the doctor finished this visit');
  });

  testWidgets('the doctor calls, skips, calls again and finishes, and the patient sees it', (tester) async {
    await openToday(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    await tap(tester, find.text('Check in'));
    await backHome(tester);
    expect(find.text('You are in the queue: number 3'), findsOneWidget);
    await signOut(tester);

    await signInAs(tester, 'sara@nabd.test');
    await tap(tester, find.byIcon(Icons.groups_outlined));
    // The line may have moved by itself while signing in.
    while (find.text('3. Sara Atef').evaluate().isEmpty) {
      final finish = find.text('Finish the visit');
      await tap(tester, finish.evaluate().isEmpty ? find.text('Call the next patient') : finish);
    }
    await tap(tester, find.text('Patient is not here'));
    expect(find.text('Nobody is with you now'), findsOneWidget);
    final next = find.ancestor(of: find.text('Call the next patient'), matching: find.byWidgetPredicate((w) => w is FilledButton));
    expect(tester.widget<FilledButton>(next).onPressed, isNull, reason: 'nobody waits');
    await tap(tester, find.text('Call'));
    expect(find.text('3. Sara Atef'), findsOneWidget);
    await tap(tester, find.text('Finish the visit'));
    await signOut(tester);

    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    expect(find.text('Check in'), findsNothing);
  });

  testWidgets('without a visit today there is no check-in', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.calendar_month_outlined));
    expect(find.text('Check in'), findsNothing);
  });

  testWidgets('a decision reaches the patient as a notification that opens the conversation', (tester) async {
    await patientWrites(tester, ['I am tired']);
    await tap(tester, find.widgetWithText(TextButton, 'End conversation'));
    await tap(tester, find.widgetWithText(FilledButton, 'End conversation'));
    await openPatientAsDoctor(tester, 'Sara Atef');
    await tap(tester, find.text('Request appointment'));
    await tester.enterText(find.byType(TextField), 'Exam');
    await tester.pump();
    await tap(tester, find.text('Send appointment request'));
    await backHome(tester);
    await signOut(tester);

    await signInAs(tester, 'patient@nabd.test');
    expect(unread(2), findsOneWidget);
    await tap(tester, find.byIcon(Icons.notifications_outlined));
    expect(find.textContaining('Exam'), findsNothing, reason: 'the reason is for staff only');
    await tap(tester, find.textContaining('the doctor recommends scheduling'));
    expect(find.text('Book an appointment'), findsOneWidget);
    await backHome(tester);
    expect(unread(1), findsOneWidget);
  });

  testWidgets('a doctor’s message notification opens the messages', (tester) async {
    await openToday(tester, 'sara@nabd.test');
    await tap(tester, find.byIcon(Icons.notifications_outlined));
    await tap(tester, find.textContaining('new message from a patient'));
    expect(find.text('Laila Omar'), findsOneWidget);
    await backHome(tester);
    expect(find.descendant(of: find.byType(Badge), matching: find.byIcon(Icons.notifications_outlined)), findsOneWidget);
    expect(find.byTooltip('Notifications'), findsOneWidget, reason: 'nothing unread');
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('queue and notifications fit a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        final en = language == 'en';
        await openToday(tester, 'patient@nabd.test', language: language, dark: dark, scale: 1.5);
        await tap(tester, find.byIcon(Icons.notifications_outlined));
        expect(find.byType(ListTile), findsOneWidget);
        await backHome(tester);
        await tap(tester, find.byIcon(Icons.calendar_month_outlined));
        await tap(tester, find.text(en ? 'Check in' : 'تسجيل الوصول'));
        expect(find.text('#3'), findsOneWidget);
        await backHome(tester);
        expect(find.byIcon(Icons.groups_outlined), findsOneWidget);
        await signOut(tester);

        await signInAs(tester, 'sara@nabd.test');
        await tap(tester, find.byIcon(Icons.groups_outlined));
        await tap(tester, find.text(en ? 'Patient is not here' : 'المريض غير موجود'));
        expect(find.text(en ? 'Nobody is with you now' : 'لا يوجد مريض معك الآن'), findsOneWidget);
      });
    }
  }
}
