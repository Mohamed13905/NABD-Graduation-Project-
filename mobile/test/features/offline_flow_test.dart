import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/network/demo/demo_backend.dart';

import '../harness.dart';
import 'booking_flow_test.dart' show wait;
import 'review_flow_test.dart' show backHome, signInAs, signOut;
import 'triage_flow_test.dart' show start, write;

void main() {
  setUpAll(prepareFonts);

  testWidgets('a message written offline is sent by itself, even after leaving the chat', (tester) async {
    final demo = DemoBackend();
    await openApp(tester, clinicSlug: 'nabd', demoBackend: demo, before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await start(tester, 'ENT');

    demo.isOffline = true;
    await write(tester, 'My ear hurts');
    expect(find.textContaining('It will be sent when you are back online'), findsOneWidget);
    expect(find.textContaining('Call 123 now'), findsWidgets);
    await backHome(tester);
    expect(find.text('1 message is waiting to be sent.'), findsOneWidget);

    // Signing out would delete it, so the app asks.
    await signOut(tester);
    expect(find.text('Sign out with unsent messages?'), findsOneWidget);
    await tap(tester, find.text('Cancel'));

    demo.isOffline = false;
    await wait(tester, 32);
    expect(find.textContaining('waiting to be sent'), findsNothing);
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await tap(tester, find.text('Previous chats'));
    await tap(tester, find.text('ENT').first);
    expect(find.text('My ear hurts'), findsOneWidget);
  });

  testWidgets('an emergency written offline still raises the alert once it is sent', (tester) async {
    final demo = DemoBackend();
    await openApp(tester, clinicSlug: 'nabd', demoBackend: demo, before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    await start(tester, 'ENT');
    demo.isOffline = true;
    await write(tester, 'I have chest pain');
    await backHome(tester);
    demo.isOffline = false;
    await wait(tester, 32);
    expect(find.textContaining('123'), findsWidgets);
    expect(find.byIcon(Icons.auto_awesome_outlined).hitTestable(), findsNothing, reason: 'the alert covers the home page');
  });

  for (final language in ['en', 'ar']) {
    testWidgets('the waiting notes fit a small phone with large text ($language)', (tester) async {
      final demo = DemoBackend();
      await openApp(tester, clinicSlug: 'nabd', demoBackend: demo, scale: 1.5, before: (s) => s.setLanguage(language));
      await signInAs(tester, 'patient@nabd.test');
      await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
      await start(tester, language == 'en' ? 'ENT' : 'الأنف والأذن والحنجرة');
      demo.isOffline = true;
      await write(tester, 'hello');
      await backHome(tester);
      await signOut(tester);
      await tap(tester, find.widgetWithText(FilledButton, language == 'en' ? 'Sign out' : 'تسجيل الخروج'));
      expect(find.byType(TextFormField), findsWidgets);
    });
  }
}
