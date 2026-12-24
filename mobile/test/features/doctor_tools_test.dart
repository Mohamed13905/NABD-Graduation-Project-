import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/json.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/articles/data/article_repository.dart';
import 'package:nabd_mobile/features/articles/presentation/article_widgets.dart';
import 'package:nabd_mobile/features/articles/presentation/my_articles_page.dart';
import 'package:nabd_mobile/features/patients/data/patient_repository.dart';
import 'package:nabd_mobile/features/patients/presentation/patient_summary.dart';

import '../harness.dart';
import '../support.dart';
import 'review_flow_test.dart' show backHome, signInAs, signOut;

final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

class CoverFiles implements FileChooser {
  bool isHuge = false;

  @override
  Future<PickedFile?> pick(FileSourceKind source) async {
    expect(source, FileSourceKind.cover);
    return PickedFile('cover.png', isHuge ? Uint8List.fromList([..._png, ...List.filled(1024 * 1024, 0)]) : _png);
  }
}

Future<CoverFiles> openDoctor(
  WidgetTester tester, {
  String email = 'sara@nabd.test',
  String language = 'en',
  bool dark = false,
  double scale = 1,
}) async {
  final files = CoverFiles();
  await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    files: files,
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await signInAs(tester, email);
  return files;
}

Future<void> openPatients(WidgetTester tester) async {
  await tester.scrollUntilVisible(find.byIcon(Icons.contacts_outlined), 100, scrollable: find.byType(Scrollable).first);
  await tap(tester, find.byIcon(Icons.contacts_outlined));
}

Future<void> openHany(WidgetTester tester) async {
  await openPatients(tester);
  await tap(tester, find.text('Hany Samir'));
}

Future<void> write(WidgetTester tester, String label, String text) async {
  await tester.ensureVisible(field(label));
  await tester.enterText(field(label), text);
  await settle(tester);
}

void main() {
  setUpAll(prepareFonts);

  test('age counts full years', () {
    final birth = DateTime(1990, 5, 20);
    expect(ageOn(DateTime(2026, 5, 19), birth), 35);
    expect(ageOn(DateTime(2026, 5, 20), birth), 36);
    expect(ageOn(DateTime(2026, 12), birth), 36);
  });

  test('a text stored twice is shown in its own language only', () {
    LocalizedText shown(String en, String ar) => writtenIn(LocalizedText(en: en, ar: ar));
    expect((shown('Sleep', 'Sleep').en, shown('Sleep', 'Sleep').ar), ('Sleep', ''));
    expect((shown('النوم', 'النوم').en, shown('النوم', 'النوم').ar), ('', 'النوم'));
    expect((shown('Sleep', 'النوم').en, shown('Sleep', 'النوم').ar), ('Sleep', 'النوم'));
  });

  test('prescriptions, comments and articles are sent as the server reads them', () async {
    final sent = <RequestOptions>[];
    final store = await memoryStore();
    final api = createApiClient(
      const AppConfig(apiBaseUrl: 'https://test/api', clinicSlug: 'nabd'),
      store,
      SessionManager(store),
      adapter: FakeServer((r) async {
        sent.add(r);
        return reply(200, {});
      }),
    );
    final patients = PatientRepository(api);
    await patients.prescribe(
      patientId: 'p1',
      specialtyKey: 'ent',
      diagnosis: ' Cold ',
      notes: ' ',
      medications: [(name: ' A ', dosage: '1', frequency: 'Daily', duration: '', instructions: '')],
      tests: [(name: 'Chest X-Ray', kind: DocumentKind.radiology)],
    );
    expect(sent.last.data, {
      'patientId': 'p1',
      'specialtyKey': 'ent',
      'diagnosis': 'Cold',
      'notes': null,
      'medications': [
        {'name': 'A', 'dosage': '1', 'frequency': 'Daily', 'duration': null, 'instructions': null},
      ],
      'tests': [
        {'name': 'Chest X-Ray', 'kind': 'radiology'},
      ],
    });
    await patients.comment('d1', ' Fine ');
    expect(sent.last.path, '/documents/d1/review');
    expect(sent.last.data, {'comment': 'Fine'});

    final articles = ArticleRepository(api);
    const text = LocalizedText(en: 'T', ar: '');
    await articles.save(id: 'a1', specialtyKey: null, title: text, body: text, cover: PickedFile('c.png', _png));
    expect((sent.last.method, sent.last.path), ('PUT', '/articles/a1'));
    expect((sent.last.data as Map)['cover'], 'data:image/png;base64,${base64Encode(_png)}');
    await articles.delete('a1');
    expect((sent.last.method, sent.last.path), ('DELETE', '/articles/a1'));
  });

  testWidgets('a doctor finds a patient by name', (tester) async {
    await openDoctor(tester);
    await openPatients(tester);
    expect(find.text('Laila Omar'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'hany');
    await settle(tester);
    expect(find.text('Laila Omar'), findsNothing);
    await tap(tester, find.text('Hany Samir'));
    expect(find.textContaining('Demo penicillin'), findsOneWidget);
    expect(find.text('No prescriptions in your specialty yet.'), findsOneWidget);
  });

  testWidgets('a doctor comments once on a shared file', (tester) async {
    await openDoctor(tester);
    await openHany(tester);
    await tap(tester, find.text('Labs and files'));
    expect(find.textContaining('Is this result normal?'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Comment for the patient'), 'Looks normal');
    await settle(tester);
    await tap(tester, find.text('Send comment'));
    expect(find.text('Looks normal'), findsOneWidget);
    expect(find.text('Send comment'), findsNothing);
  });

  testWidgets('a prescription is checked, confirmed, and reaches the patient', (tester) async {
    await openDoctor(tester);
    await openPatients(tester);
    await tap(tester, find.text('Sara Atef'));
    await tap(tester, find.text('Write a prescription'));
    final send = find.text('Send to the patient');
    await tap(tester, send);
    expect(find.text('Fill in this field.'), findsOneWidget, reason: 'the diagnosis');
    expect(find.text('Add a medicine or a test.'), findsOneWidget);

    await write(tester, 'Diagnosis', 'Demo cold');
    await write(tester, 'Medicine name', 'Demo syrup');
    await tap(tester, send);
    expect(find.text('Fill in this field.'), findsNWidgets(2), reason: 'dosage and frequency');
    await write(tester, 'Dosage', '5 ml');
    await write(tester, 'Frequency', 'Twice a day');
    await tap(tester, find.widgetWithText(ActionChip, 'CBC'));
    // Typed, but not added.
    final test = find.widgetWithText(TextField, 'Test name');
    await tester.ensureVisible(test);
    await tester.enterText(test, 'Iron level');
    await settle(tester);
    await tap(tester, send);
    expect(find.textContaining('Send this prescription to Sara Atef?'), findsOneWidget);
    expect(find.textContaining('Iron level'), findsWidgets);
    expect(find.text('• CBC'), findsOneWidget);
    await tap(tester, find.text('Send'));
    expect(find.text('Demo cold'), findsOneWidget, reason: 'the record is shown again, with the new one open');

    await backHome(tester);
    await signOut(tester);
    await signInAs(tester, 'patient@nabd.test');
    await tap(tester, find.byIcon(Icons.account_circle_outlined));
    await tap(tester, find.byIcon(Icons.folder_shared_outlined));
    expect(find.text('Demo cold'), findsOneWidget);
    expect(find.text('Demo syrup'), findsOneWidget);
  });

  testWidgets('leaving a started prescription asks first', (tester) async {
    await openDoctor(tester);
    await openHany(tester);
    await tap(tester, find.text('Write a prescription'));
    await write(tester, 'Diagnosis', 'Demo');
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Keep writing'));
    expect(find.text('Demo'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Leave'));
    expect(find.text('Patient record'), findsOneWidget);
    // Nothing was written this time.
    await tap(tester, find.text('Write a prescription'));
    await tap(tester, find.byType(BackButton));
    expect(find.text('Patient record'), findsOneWidget);
  });

  testWidgets('the queue opens a record, and back returns to the queue', (tester) async {
    await openDoctor(tester);
    await tap(tester, find.byIcon(Icons.groups_outlined));
    await tap(tester, find.text('Open the record'));
    expect(find.textContaining('Demo penicillin'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Open the record'), findsOneWidget);
  });

  testWidgets('a doctor publishes, changes and deletes only their own articles', (tester) async {
    final files = await openDoctor(tester);
    await tester.scrollUntilVisible(find.byIcon(Icons.article_outlined), 200, scrollable: find.byType(Scrollable).first);
    await tap(tester, find.byIcon(Icons.article_outlined));
    expect(find.byType(ArticleCard), findsWidgets);
    expect(find.text('Short breaks when you sit all day'), findsNothing, reason: 'another doctor wrote it');

    await tap(tester, find.text('Write an article'));
    await tap(tester, find.text('Publish'));
    expect(find.text('Fill in this field.'), findsNWidgets(4));
    await write(tester, 'Title in English', 'Demo title');
    await write(tester, 'Text in English', 'Demo text');
    files.isHuge = true;
    await tap(tester, find.text('Choose a cover image'));
    expect(find.text('The cover image must be at most 1 MB.'), findsOneWidget);
    files.isHuge = false;
    // The message covers the button for a few seconds.
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
    await tap(tester, find.text('Choose a cover image'));
    await tap(tester, find.text('Publish'));
    expect(find.text('Demo title'), findsOneWidget);

    await tap(tester, find.text('Demo title'));
    expect(find.text('Demo title'), findsOneWidget, reason: 'only in the language it was written in');
    await write(tester, 'Title in English', 'New title');
    await tap(tester, find.text('Save'));
    expect(find.text('New title'), findsOneWidget);

    await tap(tester, find.text('New title'));
    await tap(tester, find.byIcon(Icons.delete_outline));
    await tap(tester, find.text('Delete'));
    expect(find.text('New title'), findsNothing);
    expect(find.byType(ArticleCard), findsWidgets);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('doctor tools fit a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openDoctor(tester, language: language, dark: dark, scale: 1.5);
        await openPatients(tester);
        await tap(tester, find.text(language == 'en' ? 'Hany Samir' : 'هاني سمير'));
        await tap(tester, find.byType(Tab).last);
        await tap(tester, find.byIcon(Icons.edit_note));
        await tap(tester, find.byType(FilledButton));
        await backHome(tester);
        await tester.scrollUntilVisible(find.byIcon(Icons.article_outlined), 200, scrollable: find.byType(Scrollable).first);
        await tap(tester, find.byIcon(Icons.article_outlined));
        await tap(tester, find.byType(FloatingActionButton));
        await tap(tester, find.byType(FilledButton));
        expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
      });
    }
  }
}
