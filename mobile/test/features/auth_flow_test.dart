import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';

import '../harness.dart';

Future<void> english(LocalStore store) => store.setLanguage('en');

Future<void> signIn(WidgetTester tester, String email, [String password = 'nabd1234']) async {
  await tester.enterText(field('Email address'), email);
  await tester.enterText(field('Password'), password);
  await tap(tester, find.widgetWithText(FilledButton, 'Sign in'));
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('a clinic code brings that clinic’s name and colours, also after a restart', (tester) async {
    final store = await openApp(tester, before: english);
    await tester.enterText(field('Clinic code'), 'nowhere');
    await tap(tester, find.text('Find clinic'));
    expect(find.text('There is no active clinic with this code.'), findsOneWidget);

    await tester.enterText(field('Clinic code'), 'Giza');
    await tap(tester, find.text('Find clinic'));
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('Giza Care Center'), findsOneWidget);
    Color primary() => Theme.of(tester.element(find.byType(Scaffold).last)).colorScheme.primary;
    expect(primary(), const Color(0xFF6D4AA8));

    await openApp(tester, store: store);
    expect(find.text('Giza Care Center'), findsOneWidget);
    expect(primary(), const Color(0xFF6D4AA8));
  });

  testWidgets('a build for one clinic skips the choice', (tester) async {
    await openApp(tester, before: english, clinicSlug: 'giza');
    expect(find.text('Welcome back!'), findsOneWidget);
    expect(find.text('Giza Care Center'), findsOneWidget);
    expect(find.text('Change clinic'), findsNothing);
  });

  testWidgets('each role gets its own home, and signing out returns to sign-in', (tester) async {
    await openApp(tester, before: english);
    await tap(tester, find.text('Continue with NABD Clinic'));

    await signIn(tester, 'patient@nabd.test', 'wrong');
    expect(find.textContaining('incorrect'), findsOneWidget);

    for (final (email, text) in [
      ('patient@nabd.test', 'NABD AI'),
      ('mariam@nabd.test', 'Physical Therapy'),
      ('admin@nabd.test', 'Use the NABD website'),
    ]) {
      await signIn(tester, email);
      expect(find.text(text), findsOneWidget, reason: email);
      await tap(tester, find.byIcon(Icons.account_circle_outlined));
      await tap(tester, find.text('Sign out'));
      expect(find.text('Welcome back!'), findsOneWidget);
      expect(find.textContaining('session has ended'), findsNothing);
    }
  });

  testWidgets('sign-up with a code, also when the app closes in between', (tester) async {
    final store = await openApp(tester, before: english);
    await tap(tester, find.text('Continue with NABD Clinic'));
    await tap(tester, find.text('Create account'));

    await tap(tester, find.widgetWithText(FilledButton, 'Create account'));
    for (final error in ['Full name is required', 'Enter a valid email address', 'Date of birth is required', 'Select gender']) {
      expect(find.text(error), findsOneWidget);
    }

    await tester.enterText(field('Full name'), 'Omar Said');
    await tester.enterText(field('Email address'), 'omar@nabd.test');
    await tester.enterText(field('Password'), 'omar1234');
    await tap(tester, find.text('Date of birth'));
    await tap(tester, find.text('${DateTime.now().year - 30}'));
    await tap(tester, find.text('OK'));
    await tap(tester, find.text('Male'));
    await tap(tester, find.widgetWithText(FilledButton, 'Create account'));
    expect(find.textContaining('omar@nabd.test'), findsOneWidget);
    expect(find.textContaining(RegExp(r'Send a new code in \d+ s')), findsOneWidget);

    await tester.enterText(field('6-digit code'), '000000');
    await settle(tester);
    expect(find.text('The code is incorrect or has expired.'), findsOneWidget);
    // The sixth digit sends the code.
    await tester.enterText(field('6-digit code'), '123456');
    await settle(tester);
    expect(find.text('Hello, Omar Said'), findsOneWidget);
    expect(store.pendingCode('confirmEmail'), isNull);
  });

  testWidgets('comes back to the code step after a restart, and can change the email', (tester) async {
    await openApp(
      tester,
      before: (store) async {
        await store.setLanguage('en');
        await store.setClinic('nabd', const {
          'slug': 'nabd',
          'nameEn': 'NABD',
          'nameAr': 'نبض',
          'contactEmail': 'a@b.co',
          'contactPhone': '1',
          'timeZoneId': 'Africa/Cairo',
          'logoUrl': null,
          'primaryColor': '#0B8FAC',
          'secondaryColor': '#7BC1B7',
          'theme': 'light',
          'language': 'ar',
        });
        await store.setPendingCode('confirmEmail', {
          'challengeId': 'x',
          'email': 'omar@nabd.test',
          'sentAt': DateTime.now().toUtc().toIso8601String(),
        });
      },
    );
    await tap(tester, find.text('Create account'));
    expect(find.text('Confirm your email'), findsOneWidget);
    await tap(tester, find.text('Change email'));
    expect(find.text('Full name'), findsOneWidget);
  });

  testWidgets('a new password works after a reset', (tester) async {
    await openApp(tester, before: english, clinicSlug: 'nabd');
    await tap(tester, find.text('Forgot password?'));
    await tester.enterText(field('Email address'), 'patient@nabd.test');
    await tap(tester, find.text('Send code'));
    await tester.enterText(field('6-digit code'), '123456');
    await tester.enterText(field('New password'), 'better123');
    await tap(tester, find.text('Change password'));
    expect(find.text('Welcome back!'), findsOneWidget);
    await signIn(tester, 'patient@nabd.test', 'better123');
    expect(find.text('Hello, Sara Atef'), findsOneWidget);
  });

  testWidgets('a saved session that the server refuses returns to sign-in with the reason', (tester) async {
    await openApp(
      tester,
      clinicSlug: 'nabd',
      before: (store) async {
        await store.setLanguage('en');
        await store.setRefreshToken('old');
        await store.setUser(const {
          'id': '1',
          'nameEn': 'M',
          'nameAr': 'م',
          'email': 'm@nabd.test',
          'role': 'patient',
          'patientId': '2',
          'doctorId': null,
          'specialtyKeys': <String>[],
          'canUsePhysicalTherapy': false,
        });
      },
    );
    expect(find.text('Your session has ended. Sign in again.'), findsOneWidget);
  });

  for (final theme in ['light', 'dark']) {
    for (final language in ['ar', 'en']) {
      testWidgets('$theme $language: no overflow on a small phone with large text', (tester) async {
        final ar = language == 'ar';
        await openApp(
          tester,
          scale: 1.5,
          before: (store) async {
            await store.setTheme(theme);
            await store.setLanguage(language);
          },
        );
        await tester.enterText(field(ar ? 'رمز العيادة' : 'Clinic code'), 'giza');
        await tap(tester, find.widgetWithText(FilledButton, ar ? 'بحث عن العيادة' : 'Find clinic'));
        await tap(tester, find.widgetWithText(FilledButton, ar ? 'تسجيل الدخول' : 'Sign in'));
        await tap(tester, find.text(ar ? 'إنشاء حساب' : 'Create account'));
        await tap(tester, find.widgetWithText(FilledButton, ar ? 'إنشاء حساب' : 'Create account'));
        await tap(tester, find.text(ar ? 'تسجيل الدخول' : 'Sign in'));
        await tap(tester, find.text(ar ? 'نسيت كلمة المرور؟' : 'Forgot password?'));
        await tester.enterText(find.byType(TextFormField), 'sara@nabd.test');
        await tap(tester, find.byType(FilledButton));
        expect(find.byType(TextFormField), findsNWidgets(2));
        await tester.enterText(find.byType(TextFormField).first, '123456');
        await tester.enterText(find.byType(TextFormField).last, 'better123');
        await tap(tester, find.byType(FilledButton));
        await tester.enterText(find.byType(TextFormField).first, 'sara@nabd.test');
        await tester.enterText(find.byType(TextFormField).last, 'better123');
        await tap(tester, find.byType(FilledButton));
        await tap(tester, find.byIcon(Icons.account_circle_outlined));
        expect(find.text(ar ? 'تسجيل الخروج' : 'Sign out'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
