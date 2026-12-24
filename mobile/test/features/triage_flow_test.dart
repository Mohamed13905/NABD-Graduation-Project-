import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';
import 'package:nabd_mobile/features/triage/presentation/emergency.dart';

import '../harness.dart';

class _Files implements FileChooser {
  @override
  Future<PickedFile?> pick(FileSourceKind source) async => PickedFile('result.pdf', Uint8List.fromList('%PDF-1.7'.codeUnits));
}

Future<LocalStore> openTriage(WidgetTester tester, {String language = 'en', bool dark = true, double scale = 1}) async {
  final store = await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    files: _Files(),
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await tester.enterText(find.byType(TextFormField).first, 'patient@nabd.test');
  await tester.enterText(find.byType(TextFormField).last, 'nabd1234');
  await tap(tester, find.byType(FilledButton));
  await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
  return store;
}

Future<void> start(WidgetTester tester, String specialty) async {
  // Also from the previous chats.
  if (find.byType(FloatingActionButton).evaluate().isNotEmpty) await tap(tester, find.byType(FloatingActionButton));
  // It stays ticked while the page is open.
  if (tester.widget<Checkbox>(find.byType(Checkbox)).value == false) await tap(tester, find.byType(Checkbox));
  await tap(tester, find.text(specialty));
}

Future<void> write(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.byIcon(Icons.send));
  await settle(tester);
}

void main() {
  setUpAll(prepareFonts);

  testWidgets('the specialty opens only after agreeing', (tester) async {
    await openTriage(tester);
    await tap(tester, find.text('Previous chats'));
    expect(find.text('No conversations yet'), findsOneWidget);
    await tap(tester, find.text('New conversation'));
    await tap(tester, find.text('ENT'));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Tick this box first, then choose your specialty.'), findsOneWidget);
    await start(tester, 'ENT');
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a chat is written, kept as a draft, and ended for review', (tester) async {
    await openTriage(tester);
    await start(tester, 'ENT');
    expect(find.text('End conversation'), findsNothing);

    await tester.enterText(find.byType(TextField), 'My ear hurts');
    await tap(tester, find.byType(BackButton));
    await start(tester, 'ENT');
    await tap(tester, find.byIcon(Icons.attach_file));
    await tap(tester, find.text('Choose a PDF'));
    expect(find.text('result.pdf'), findsOneWidget);
    await write(tester, 'My ear hurts');
    expect(find.text('When did the symptoms start?'), findsOneWidget);
    expect(find.text('result.pdf'), findsOneWidget);
    await write(tester, 'Two days ago');
    await write(tester, 'No');
    expect(find.textContaining('A preliminary assessment is ready for the doctor'), findsOneWidget);

    await tap(tester, find.widgetWithText(TextButton, 'End conversation'));
    await tap(tester, find.widgetWithText(FilledButton, 'End conversation'));
    expect(find.textContaining('was sent for medical review'), findsOneWidget);
    expect(find.text('Awaiting doctor review'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Previous chats'));
    expect(find.text('Awaiting doctor review'), findsOneWidget);
  });

  testWidgets('a question for another specialty carries the text to a new chat', (tester) async {
    await openTriage(tester);
    await start(tester, 'ENT');
    await write(tester, 'My tooth hurts');
    expect(find.text('This belongs to another specialty.'), findsOneWidget);
    await tap(tester, find.text('Choose another specialty'));
    await start(tester, 'Internal Medicine');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'My tooth hurts');
  });

  testWidgets('an emergency covers the screen, stops the chat, and cannot be dismissed by back', (tester) async {
    await openTriage(tester);
    await start(tester, 'ENT');
    await write(tester, 'I have chest pain');
    expect(find.byType(EmergencyPage), findsOneWidget);
    expect(find.text('Call 123'), findsOneWidget);
    expect(find.textContaining('Do not wait for the doctor’s reply'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(EmergencyPage), findsOneWidget);

    await tap(tester, find.text('I understand'));
    expect(find.byType(EmergencyPage), findsNothing);
    expect(find.text('This chat has stopped because of a possible emergency.'), findsOneWidget);
    expect(find.byType(EmergencyPanel), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('the emergency alert also appears after leaving the chat', (tester) async {
    await openTriage(tester);
    await start(tester, 'ENT');
    await tester.enterText(find.byType(TextField), 'I have chest pain');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    // Leaves before the answer arrives.
    await tester.tap(find.byType(BackButton));
    await settle(tester);
    expect(find.byType(EmergencyPage), findsOneWidget);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('every triage screen fits a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openTriage(tester, language: language, dark: dark, scale: 1.5);
        await start(tester, language == 'en' ? 'ENT' : 'الأنف والأذن والحنجرة');
        await write(tester, language == 'en' ? 'My tooth hurts' : 'أسناني تؤلمني');
        await write(tester, language == 'en' ? 'I have chest pain' : 'عندي ألم في الصدر');
        expect(find.byType(EmergencyPage), findsOneWidget);
        await tap(tester, find.byType(TextButton).last);
        expect(find.byType(EmergencyPanel), findsOneWidget);
        await tap(tester, find.byType(BackButton));
        await tap(tester, find.byIcon(Icons.history));
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      });
    }
  }
}
