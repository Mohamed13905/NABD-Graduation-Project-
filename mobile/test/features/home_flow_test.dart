import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/features/home/presentation/account_page.dart';
import 'package:nabd_mobile/core/contracts/clinic_dtos.dart';
import 'package:nabd_mobile/core/widgets/app_dropdown.dart';

import '../harness.dart';
import 'review_flow_test.dart' show signInAs, signOut;

void main() {
  test('an avatar shows the letter of the name, not of the title', () {
    expect(['Dr. Sara Nabil', 'د. سارة نبيل', 'Drew Adel', 'دينا', ' '].map(initialOf), ['S', 'س', 'D', 'د', '']);
  });

  setUpAll(prepareFonts);

  testWidgets('the introduction is shown once, then the clinic choice', (tester) async {
    final store = await openApp(tester, showsWelcome: true, before: (s) => s.setLanguage('en'));
    expect(find.text('Choose your perfect doctor'), findsOneWidget);
    await tap(tester, find.text('Next'));
    expect(find.text('Schedule your appointments'), findsOneWidget);
    await tap(tester, find.text('Back'));
    expect(find.text('Choose your perfect doctor'), findsOneWidget);
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Next'));
    await tap(tester, find.text('Get started'));
    expect(find.text('Choose your clinic'), findsOneWidget);

    await openApp(tester, store: store, showsWelcome: true);
    expect(find.text('Choose your clinic'), findsOneWidget);
  });

  testWidgets('doctors have their own side of the sign-in page', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', before: (s) => s.setLanguage('en'));
    expect(find.text('Create account'), findsOneWidget);
    await tap(tester, find.text('Doctor'));
    expect(find.text('Welcome, Doctor'), findsOneWidget);
    expect(find.text('Create account'), findsNothing);
    await tap(tester, find.text('Fill in the demo account'));
    await tap(tester, find.widgetWithText(FilledButton, 'Sign in'));
    expect(find.text('Here is what needs you today.'), findsOneWidget);
  });

  testWidgets('a doctor found by search is already chosen when booking', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', size: const Size(400, 900), before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.text('Search for a doctor or specialty'));
    await tester.enterText(find.byType(TextField), 'nobody');
    await tester.pump();
    expect(find.text('No doctors match your search.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'sara');
    await tester.pump();
    expect(find.text('Dr. Sara Nabil'), findsOneWidget);
    await tap(tester, find.text('Book'));
    final chosen = tester.widget<AppDropdown<DoctorDto>>(find.byType(AppDropdown<DoctorDto>)).value;
    expect(chosen?.name.of('en'), 'Dr. Sara Nabil');
  });

  for (final (theme, language) in [('light', 'en'), ('dark', 'ar')]) {
    testWidgets('$theme $language: the new pages fit a small phone with large text', (tester) async {
      await openApp(
        tester,
        clinicSlug: 'nabd',
        showsWelcome: true,
        scale: 1.5,
        before: (s) async {
          await s.setLanguage(language);
          await s.setTheme(theme);
        },
      );
      for (var i = 0; i < 3; i++) {
        await tap(tester, find.byType(FilledButton));
      }
      await tap(tester, find.byIcon(Icons.medical_services_outlined).last);
      await signInAs(tester, 'patient@nabd.test');
      final list = find.byType(Scrollable).first;
      for (var i = 0; i < 6; i++) {
        await tester.drag(list, const Offset(0, -300));
        await settle(tester);
      }
      await tap(tester, find.byIcon(Icons.calendar_month_outlined));
      await tap(tester, find.byIcon(Icons.home_rounded));
      await tester.scrollUntilVisible(find.byIcon(Icons.search), -200, scrollable: find.byType(Scrollable).first);
      await tap(tester, find.byIcon(Icons.search));
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await settle(tester);
      await tap(tester, find.byType(BackButton));
      await signOut(tester);
      await signInAs(tester, 'mariam@nabd.test');
      expect(find.byIcon(Icons.auto_awesome_outlined), findsNothing, reason: 'the AI chat is for patients');
      expect(tester.takeException(), isNull);
    });
  }
}
