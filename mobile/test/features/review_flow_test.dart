import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/widgets/status_badge.dart';

import '../harness.dart';

Future<void> signInAs(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextFormField).first, email);
  await tester.enterText(find.byType(TextFormField).last, 'nabd1234');
  await tap(tester, find.byType(FilledButton));
}

Future<void> signOut(WidgetTester tester) async {
  await tap(tester, find.byIcon(Icons.account_circle_outlined));
  await tap(tester, find.textContaining(RegExp('^(Sign out|تسجيل الخروج)\$')));
}

Future<void> openInbox(
  WidgetTester tester, {
  String email = 'sara@nabd.test',
  String language = 'en',
  bool dark = true,
  double scale = 1,
}) async {
  await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await signInAs(tester, email);
  await tap(tester, find.byIcon(Icons.fact_check_outlined));
}

/// A patient's whole visit to the AI chat in Internal Medicine, up to its review.
Future<void> patientWrites(WidgetTester tester, List<String> messages) async {
  await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'));
  await signInAs(tester, 'patient@nabd.test');
  await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
  await tap(tester, find.byType(FloatingActionButton));
  await tap(tester, find.byType(Checkbox));
  await tap(tester, find.text('Internal Medicine'));
  for (final message in messages) {
    await tester.enterText(find.byType(TextField), message);
    await tester.tap(find.byIcon(Icons.send));
    await settle(tester);
  }
}

Future<void> backHome(WidgetTester tester) async {
  while (find.byType(BackButton).evaluate().isNotEmpty) {
    await tap(tester, find.byType(BackButton));
  }
}

Future<void> openPatientAsDoctor(WidgetTester tester, String name) async {
  await backHome(tester);
  await signOut(tester);
  await signInAs(tester, 'sara@nabd.test');
  await tap(tester, find.byIcon(Icons.fact_check_outlined));
  await tester.scrollUntilVisible(find.text(name), 150, scrollable: find.byType(Scrollable).last);
  await tap(tester, find.text(name));
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('the inbox opens on waiting items, the urgent one first, and filters by status', (tester) async {
    await openInbox(tester);
    expect(find.byType(StatusBadge), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('Hany Samir')).dy, lessThan(tester.getTopLeft(find.text('Laila Omar')).dy));
    expect(find.text('Urgent'), findsOneWidget);

    for (final (status, name) in [
      ('Confirmed by doctor', 'Karim Fathy'),
      ('Appointment required', 'Nada Hassan'),
      ('Appointment confirmed', 'Omar Zaki'),
    ]) {
      await tap(tester, find.widgetWithText(ChoiceChip, status));
      expect(find.byType(StatusBadge), findsOneWidget, reason: status);
      expect(find.text(name), findsOneWidget);
    }
    await tap(tester, find.widgetWithText(ChoiceChip, 'Edited by doctor'));
    expect(find.text('Nothing to review.'), findsOneWidget);
    await tap(tester, find.widgetWithText(ChoiceChip, 'In progress'));
    expect(find.textContaining('Chats in progress are private'), findsOneWidget);
  });

  testWidgets('the transcript shows the assessment, and a decided item offers no action', (tester) async {
    await openInbox(tester);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Appointment required'));
    await tap(tester, find.text('Nada Hassan'));
    expect(find.text('Confirm AI response'), findsNothing);
    expect(find.text('Requested an appointment'), findsOneWidget);
    expect(find.text('فحص سريري'), findsOneWidget);
    await tap(tester, find.text('Transcript'));
    expect(find.textContaining('hidden from the patient'), findsOneWidget);
  });

  testWidgets('confirming shows the exact text first', (tester) async {
    await openInbox(tester);
    await tap(tester, find.text('Laila Omar'));
    await tap(tester, find.text('Confirm AI response'));
    expect(find.textContaining('اشرب الماء واسترح'), findsOneWidget);
    await tap(tester, find.text('Confirm and send'));
    expect(find.text('Confirmed by doctor'), findsOneWidget);
    expect(find.text('Confirm AI response'), findsNothing);
  });

  testWidgets('an appointment needs a reason, which is kept as a draft', (tester) async {
    await openInbox(tester);
    await tap(tester, find.text('Laila Omar'));
    await tap(tester, find.text('Request appointment'));
    FilledButton button() => tester.widget(find.widgetWithText(FilledButton, 'Send appointment request'));
    expect(button().onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'Needs an exam');
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Request appointment'));
    expect(find.text('Needs an exam'), findsOneWidget);
    await tap(tester, find.text('Send appointment request'));
    expect(find.text('Appointment required'), findsOneWidget);
  });

  testWidgets('a patient gets the doctor’s own text, and never the AI’s', (tester) async {
    await patientWrites(tester, ['I am tired', 'Two days', 'No']);
    await tap(tester, find.widgetWithText(TextButton, 'End conversation'));
    await tap(tester, find.widgetWithText(FilledButton, 'End conversation'));
    expect(find.textContaining('Rest and drink water'), findsNothing);

    await openPatientAsDoctor(tester, 'Sara Atef');
    await tap(tester, find.text('Edit'));
    FilledButton button() => tester.widget(find.widgetWithText(FilledButton, 'Send edited response'));
    expect(button().onPressed, isNull, reason: 'unchanged');
    await tester.enterText(find.byType(TextField), 'Please have a blood test.');
    await tester.pump();
    await tap(tester, find.text('Send edited response'));
    expect(find.text('Edited by doctor'), findsOneWidget);

    await backHome(tester);
    await signOut(tester);
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await tap(tester, find.text('Internal Medicine'));
    expect(find.text('Please have a blood test.'), findsOneWidget);
    expect(find.textContaining('Rest and drink water'), findsNothing);
  });

  testWidgets('an emergency is marked as seen without deciding', (tester) async {
    await patientWrites(tester, ['I have chest pain']);
    await tap(tester, find.text('I understand'));
    await openPatientAsDoctor(tester, 'Sara Atef');
    expect(find.text('Emergency'), findsOneWidget);
    await tap(tester, find.text('I have seen this'));
    expect(find.text('A staff member has seen this emergency.'), findsOneWidget);
    expect(find.text('Awaiting doctor review'), findsOneWidget);
    expect(find.text('Confirm AI response'), findsOneWidget);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('every review screen fits a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openInbox(tester, language: language, dark: dark, scale: 1.5);
        await tap(tester, find.text(language == 'en' ? 'Hany Samir' : 'هاني سمير'));
        await tap(tester, find.byType(Tab).last);
        await tap(tester, find.byType(Tab).first);
        for (final open in [find.byType(FilledButton), find.byType(OutlinedButton).first, find.byType(OutlinedButton).last]) {
          await tap(tester, open);
          expect(find.byType(BackButton), findsOneWidget);
          await tap(tester, find.byType(BackButton));
        }
      });
    }
  }
}
