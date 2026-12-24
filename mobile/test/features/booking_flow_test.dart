import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

import '../harness.dart';
import 'review_flow_test.dart' show backHome, openPatientAsDoctor, patientWrites, signInAs, signOut;

Future<LocalStore> openAppointments(WidgetTester tester, {String language = 'en', bool dark = true, double scale = 1}) async {
  final store = await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await signInAs(tester, 'patient@nabd.test');
  await tap(tester, find.byIcon(Icons.calendar_month_outlined));
  return store;
}

/// Picks the first choice other than the shown one in the [index]th dropdown.
Future<void> pick(WidgetTester tester, int index, String text) async {
  await tap(tester, find.byWidgetPredicate((w) => w is DropdownButtonFormField).at(index));
  await tester.tap(find.text(text).last);
  await settle(tester);
}

/// A spinner never settles, so these screens are given time instead.
Future<void> wait(WidgetTester tester, [int seconds = 3]) async {
  for (var i = 0; i < seconds * 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> choose(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(text));
  await wait(tester);
}

Future<void> reserve(WidgetTester tester, {String time = '10:30', String button = 'Reserve this time'}) async {
  await tap(tester, find.text(time));
  await tap(tester, find.text(button));
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('a doctor’s request becomes a confirmed visit, and only through the server', (tester) async {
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
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await tap(tester, find.text('Previous chats'));
    await tap(tester, find.text('Internal Medicine'));
    await tap(tester, find.text('Book an appointment'));
    expect(find.textContaining('Your doctor asked to see you'), findsOneWidget);
    expect(find.text('Internal Medicine'), findsOneWidget);
    await pick(tester, 1, 'Nasr City');
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '11:00')).onSelected, isNull, reason: 'taken');
    await reserve(tester);

    // Paymob needs a phone number, which this account does not have yet.
    expect(find.text('Waiting for payment'), findsOneWidget);
    expect(find.textContaining('10:30'), findsOneWidget);
    await tap(tester, find.text('Pay 400 EGP'));
    await tester.enterText(find.byType(TextField), '01000000000');
    await tester.pump();
    await choose(tester, 'Save and pay');

    // Leaving the payment page proves nothing.
    expect(find.text('Demo payment page'), findsOneWidget);
    await tester.tap(find.byType(CloseButton));
    await wait(tester);
    expect(find.text('Waiting for the payment result…'), findsOneWidget);

    await choose(tester, 'Open the payment page');
    await choose(tester, 'Simulate failed payment');
    expect(find.text('Payment did not go through'), findsOneWidget);

    await tap(tester, find.text('Try again'));
    await choose(tester, 'Pay 400 EGP');
    await choose(tester, 'Simulate successful payment');
    expect(find.text('Booking confirmed'), findsOneWidget);

    await tap(tester, find.text('My appointments'));
    expect(find.text('Appointment confirmed'), findsOneWidget);
    await backHome(tester);
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await tap(tester, find.text('Previous chats'));
    expect(find.text('Appointment confirmed'), findsOneWidget);
  });

  testWidgets('an unfinished payment is followed up instead of starting a second one', (tester) async {
    final store = await openAppointments(tester);
    await tap(tester, find.byType(FloatingActionButton));
    await pick(tester, 0, 'ENT');
    await pick(tester, 1, 'Nasr City');
    await reserve(tester);
    await tap(tester, find.text('Pay 400 EGP'));
    await tester.enterText(find.byType(TextField), '01000000000');
    await tester.pump();
    await choose(tester, 'Save and pay');
    await tester.tap(find.byType(CloseButton));
    await wait(tester);
    await choose(tester, 'My appointments');
    final started = store.payment('00000000-0000-0000-0000-000000000101');
    expect(started, isNotNull);

    await tester.tap(find.text('Complete payment'));
    await wait(tester);
    expect(find.text('Waiting for the payment result…'), findsOneWidget);
    await choose(tester, 'Open the payment page');
    await choose(tester, 'Simulate successful payment');
    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(store.payment('00000000-0000-0000-0000-000000000101'), isNull);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('every booking screen fits a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        final en = language == 'en';
        await openAppointments(tester, language: language, dark: dark, scale: 1.5);
        await tap(tester, find.byType(FloatingActionButton));
        await pick(tester, 0, en ? 'Physical Therapy' : 'العلاج الطبيعي');
        await pick(tester, 1, en ? 'Nasr City' : 'مدينة نصر');
        await reserve(tester, button: en ? 'Reserve this time' : 'احجز هذا الوقت');
        await tap(tester, find.byType(FilledButton));
        await tester.enterText(find.byType(TextField), '01000000000');
        await tester.pump();
        await choose(tester, en ? 'Save and pay' : 'حفظ ودفع');
        await choose(tester, en ? 'Simulate successful payment' : 'محاكاة دفع ناجح');
        await tap(tester, find.text(en ? 'My appointments' : 'مواعيدي'));

        // Move it, then cancel it.
        await tap(tester, find.byType(OutlinedButton));
        await reserve(tester, time: '12:00', button: en ? 'Move to this time' : 'نقل الموعد لهذا الوقت');
        expect(find.textContaining('12:00'), findsOneWidget);
        // The message at the bottom covers the button for a moment.
        await wait(tester, 5);
        await tap(tester, find.widgetWithText(TextButton, en ? 'Cancel appointment' : 'إلغاء الموعد'));
        await tap(tester, find.widgetWithText(FilledButton, en ? 'Cancel appointment' : 'إلغاء الموعد'));
        expect(find.text(en ? 'Cancelled' : 'ملغي'), findsOneWidget);
      });
    }
  }
}
