import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../harness.dart';
import 'review_flow_test.dart' show backHome, signInAs, signOut;

Future<void> openMessages(
  WidgetTester tester, {
  String email = 'patient@nabd.test',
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
}

Future<void> wait(WidgetTester tester, int milliseconds) async {
  for (var i = 0; i < milliseconds; i += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Color? iconColor(WidgetTester tester, Finder icon) => tester.widget<Icon>(icon).color;

void main() {
  setUpAll(prepareFonts);

  testWidgets('a patient reads a message, answers, and sees the receipts turn blue', (tester) async {
    await openMessages(tester);
    expect(find.text('1 unread message'), findsOneWidget);
    await tap(tester, find.text('Messages'));
    await tap(tester, find.text('Dr. Sara Nabil'));
    expect(find.textContaining('How do you feel today?'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Much better');
    await tester.tap(find.byIcon(Icons.send));
    await wait(tester, 800);
    expect(find.byIcon(Icons.done), findsOneWidget);
    expect(iconColor(tester, find.byIcon(Icons.done)), isNot(const Color(0xFF0B8FAC)));
    await wait(tester, 1000);
    expect(find.byIcon(Icons.done), findsNothing);
    expect(iconColor(tester, find.byIcon(Icons.done_all).first), isNot(const Color(0xFF0B8FAC)), reason: 'delivered is still gray');
    await wait(tester, 1500);
    expect(iconColor(tester, find.byIcon(Icons.done_all).first), const Color(0xFF0B8FAC));

    // The answer arrives by itself.
    expect(find.textContaining('automatic demo reply'), findsNothing);
    await wait(tester, 2000);
    expect(find.textContaining('automatic demo reply'), findsOneWidget);
    await settle(tester);
    await backHome(tester);
    expect(find.textContaining('unread message'), findsNothing);
  });

  testWidgets('each doctor sees only their own patients’ messages', (tester) async {
    await openMessages(tester, email: 'mariam@nabd.test');
    await tap(tester, find.text('Messages'));
    expect(find.text('Karim Fathy'), findsOneWidget);
    expect(find.text('Laila Omar'), findsNothing);
    await backHome(tester);
    await signOut(tester);

    await signInAs(tester, 'sara@nabd.test');
    await tap(tester, find.text('Messages'));
    expect(find.text('Laila Omar'), findsOneWidget);
    expect(find.text('Karim Fathy'), findsNothing);
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pump();
    expect(find.text('No matching conversations'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ليلى');
    await tester.pump();
    expect(find.text('Laila Omar'), findsOneWidget);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('messages fit a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openMessages(tester, language: language, dark: dark, scale: 1.5);
        await tester.scrollUntilVisible(find.byIcon(Icons.chat_bubble_outline), 100, scrollable: find.byType(Scrollable).first);
        await tap(tester, find.byIcon(Icons.chat_bubble_outline));
        await tap(tester, find.byIcon(Icons.person_outline).first);
        await tester.enterText(
          find.byType(TextField),
          language == 'en' ? 'A long answer about how I feel today' : 'إجابة طويلة عن حالتي اليوم',
        );
        await tester.tap(find.byIcon(Icons.send));
        await wait(tester, 5000);
        await settle(tester);
        expect(find.byIcon(Icons.done_all), findsNWidgets(2));
      });
    }
  }
}
