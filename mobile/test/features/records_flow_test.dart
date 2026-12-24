import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/enums.dart';
import 'package:nabd_mobile/core/contracts/json.dart';
import 'package:nabd_mobile/core/contracts/session_dtos.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/features/records/data/records_repository.dart';
import 'package:nabd_mobile/features/records/presentation/profile_page.dart';

import '../harness.dart';
import '../support.dart';
import 'booking_flow_test.dart' show pick;
import 'review_flow_test.dart' show backHome, signInAs, signOut;

final _pdf = Uint8List.fromList(utf8.encode('%PDF-1.7'));

/// Gives a PDF, or the failure of a file the app refuses.
class RecordFiles implements FileChooser {
  bool refuses = false;

  @override
  Future<PickedFile?> pick(FileSourceKind source) async =>
      refuses ? throw const ApiFailure(FailureKind.validation, code: 'file.size') : PickedFile('scan.pdf', _pdf);
}

Future<RecordFiles> openAccount(
  WidgetTester tester, {
  String email = 'patient@nabd.test',
  String language = 'en',
  bool dark = false,
  double scale = 1,
}) async {
  final files = RecordFiles();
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
  await tap(tester, find.byIcon(Icons.account_circle_outlined));
  return files;
}

Future<void> chooseFile(WidgetTester tester) async {
  await tap(tester, find.byIcon(Icons.cloud_upload_outlined));
  await tap(tester, find.byIcon(Icons.picture_as_pdf_outlined));
}

void main() {
  setUpAll(prepareFonts);

  test('entries are split at Arabic and English commas', () {
    expect(splitEntries(' Penicillin, البنسلين، ,Dust '), ['Penicillin', 'البنسلين', 'Dust']);
    expect(splitEntries('  '), isEmpty);
  });

  test('a new name changes this language only, unless both were the same', () {
    (String, String) after(LocalizedText old, String language) {
      final name = renamed(old, 'X', language);
      return (name.en, name.ar);
    }

    const both = LocalizedText(en: 'Sara', ar: 'ساره');
    expect(after(both, 'en'), ('X', 'ساره'));
    expect(after(both, 'ar'), ('Sara', 'X'));
    expect(after(const LocalizedText(en: 'Sara', ar: 'Sara'), 'en'), ('X', 'X'));
  });

  test('requests match the contract', () async {
    late FakeServer server;
    server = FakeServer((r) async => r.path == '/me' ? reply(200, {...userJson, 'nameEn': 'New'}) : reply(200, <String, Object?>{}));
    final store = await memoryStore();
    final session = SessionManager(store);
    final api = createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, session, adapter: server);
    await session.start(SessionDto.fromJson(sessionJson('t', DateTime.now().add(const Duration(minutes: 15)))));
    final records = RecordsRepository(api, session);
    addTearDown(records.dispose);

    await records.saveProfile(
      name: const LocalizedText(en: 'New', ar: 'جديد'),
      dateOfBirth: DateTime(1990, 1, 9),
      phone: ' ',
      area: '',
      bloodType: 'O+',
      allergies: ['Dust'],
      chronic: [],
    );
    expect(server.requests.first.data, {
      'nameEn': 'New',
      'nameAr': 'جديد',
      'dateOfBirth': '1990-01-09',
      'phone': null,
      'area': null,
      'bloodType': 'O+',
      'allergies': ['Dust'],
      'chronic': <String>[],
    });
    expect(session.user.value!.name.en, 'New');

    Future<Map<String, String>> fields(Future<void> upload) async {
      await upload;
      return Map.fromEntries((server.requests.last.data as FormData).fields);
    }

    expect(await fields(records.upload(PickedFile('a.pdf', _pdf), kind: DocumentKind.lab)), {'kind': 'lab'});
    expect(await fields(records.upload(PickedFile('a.pdf', _pdf), kind: DocumentKind.radiology, specialtyKey: 'ent', note: ' Knee ')), {
      'kind': 'radiology',
      'specialtyKey': 'ent',
      'note': 'Knee',
    });
  });

  testWidgets('the profile is checked, saved and shown again', (tester) async {
    await openAccount(tester);
    await tap(tester, find.text('My profile'));
    await tester.enterText(field('Phone number'), '12');
    await settle(tester);
    await tap(tester, find.text('Save'));
    expect(find.text('Enter a valid phone number.'), findsOneWidget);
    await tester.enterText(field('Phone number'), '0100 000 0000');
    await tester.enterText(field('Full name'), 'Sara Adel');
    await tester.enterText(field('Allergies'), 'Dust, Penicillin');
    await settle(tester);
    await tester.ensureVisible(find.text('Blood type'));
    await pick(tester, 1, '\u2066O+\u2069');
    await tap(tester, find.text('Save'));
    expect(find.text('Profile saved'), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    expect(find.text('Hello, Sara Adel'), findsOneWidget);
    await tap(tester, find.byIcon(Icons.account_circle_outlined));
    await tap(tester, find.text('My profile'));
    expect(find.text('0100 000 0000'), findsOneWidget);
    expect(find.text('Dust, Penicillin'), findsOneWidget);
    expect(find.text('\u2066O+\u2069'), findsOneWidget);
  });

  testWidgets('a private file stays private, and a shared one gets a comment and a notification', (tester) async {
    final files = await openAccount(tester);
    await tap(tester, find.text('Medical history'));
    expect(find.text('Demo vitamin D'), findsOneWidget);
    await tap(tester, find.text('Upload a file'));

    files.refuses = true;
    await chooseFile(tester);
    expect(find.text('The file must be at most 10 MB.'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    files.refuses = false;
    await chooseFile(tester);
    expect(find.text('No doctor sees this file.'), findsOneWidget);
    await tap(tester, find.widgetWithText(FilledButton, 'Upload'));
    await tap(tester, find.text('Labs and files'));
    expect(find.text('Only you can see this file.'), findsOneWidget);

    await tap(tester, find.byType(FloatingActionButton));
    await chooseFile(tester);
    await tester.ensureVisible(find.text('Who can see it'));
    await pick(tester, 1, 'Doctors: ENT');
    expect(find.textContaining('and your medical record'), findsOneWidget, reason: 'sharing a file shares more than the file');
    await tap(tester, find.widgetWithText(FilledButton, 'Upload'));
    if (find.text('Waiting for a doctor: ENT').evaluate().isEmpty) await tap(tester, find.text('Labs and files'));
    expect(find.text('Waiting for a doctor: ENT'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await settle(tester);
    expect(find.text('Waiting for a doctor: ENT'), findsNothing);
    expect(find.textContaining('automatic demo comment'), findsOneWidget);

    await backHome(tester);
    await tap(tester, find.byIcon(Icons.notifications_outlined));
    await tap(tester, find.textContaining('commented on a file'));
    expect(find.text('Medical history'), findsOneWidget);
  });

  testWidgets('insurance is shown, or says how to add it', (tester) async {
    await openAccount(tester);
    await tap(tester, find.text('Medical insurance'));
    expect(find.text('Demo Insurance'), findsOneWidget);
    expect(find.text('\u206880%\u2069'), findsOneWidget);
    expect(find.text('Valid'), findsOneWidget);
  });

  testWidgets('doctors have no patient pages in their account', (tester) async {
    await openAccount(tester, email: 'sara@nabd.test');
    expect(find.text('My profile'), findsNothing);
    expect(find.text('Medical insurance'), findsNothing);
    await signOut(tester);
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('records pages fit a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openAccount(tester, language: language, dark: dark, scale: 1.5);
        Future<void> scroll() async {
          await tester.drag(find.byType(Scrollable).last, const Offset(0, -1200));
          await settle(tester);
        }

        await tap(tester, find.byIcon(Icons.badge_outlined));
        await tap(tester, find.byType(FilledButton));
        await backHome(tester);
        await tap(tester, find.byIcon(Icons.account_circle_outlined));
        await tap(tester, find.byIcon(Icons.health_and_safety_outlined));
        await backHome(tester);
        await tap(tester, find.byIcon(Icons.account_circle_outlined));
        await tap(tester, find.byIcon(Icons.folder_shared_outlined));
        await scroll();
        await tap(tester, find.byType(Tab).last);
        expect(find.byIcon(Icons.science_outlined), findsWidgets);
        await tap(tester, find.byType(FloatingActionButton));
        await chooseFile(tester);
        await tap(tester, find.byType(FilledButton));
        expect(find.byType(TabBar), findsOneWidget);
      });
    }
  }
}
