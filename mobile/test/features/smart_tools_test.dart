import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/error/api_failure.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/voice/audio_message_bubble.dart';
import 'package:nabd_mobile/core/voice/voice_recorder.dart';
import 'package:nabd_mobile/core/voice/voice_service.dart';
import 'package:nabd_mobile/core/widgets/feature_tile.dart';
import 'package:nabd_mobile/features/clinic/presentation/care_areas.dart';
import 'package:nabd_mobile/features/exercises/data/exercise_library.dart';
import 'package:nabd_mobile/features/labs/data/analysis_service.dart';
import 'package:nabd_mobile/features/labs/data/lab_reference.dart';

import '../harness.dart';
import 'review_flow_test.dart' show signInAs;

final _m4a = Uint8List.fromList([0, 0, 0, 24, ...'ftypM4A '.codeUnits, 0, 0, 0, 0]);
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

class _Voice extends VoiceService {
  _Voice({super.transcriber});

  ApiFailure? denies;
  ApiFailure? refuses;
  int cancelled = 0;
  final played = <Uint8List>[];
  final players = <_Player>[];

  @override
  VoiceCapture capture() => _Capture(this);

  @override
  VoicePlayer player() {
    players.add(_Player(this));
    return players.last;
  }
}

class _Capture implements VoiceCapture {
  _Capture(this._voice);

  final _Voice _voice;
  final _levels = StreamController<double>.broadcast();

  @override
  Stream<double> get levels => _levels.stream;

  @override
  Future<void> start() async {
    if (_voice.denies case final failure?) throw failure;
  }

  @override
  Future<VoiceRecording> stop() async {
    if (_voice.refuses case final failure?) throw failure;
    return VoiceRecording(PickedFile.voice(_m4a, const Duration(seconds: 12)), const Duration(seconds: 12));
  }

  @override
  Future<void> cancel() async => _voice.cancelled++;

  @override
  Future<void> close() async => _levels.close();
}

class _Player implements VoicePlayer {
  _Player(this._voice);

  final _Voice _voice;
  final positionsOut = StreamController<Duration>.broadcast(sync: true);
  final _durations = StreamController<Duration>.broadcast(sync: true);
  final _playing = StreamController<bool>.broadcast(sync: true);
  Duration? soughtTo;

  @override
  Stream<Duration> get positions => positionsOut.stream;
  @override
  Stream<Duration> get durations => _durations.stream;
  @override
  Stream<bool> get playing => _playing.stream;

  @override
  Future<void> load(Uint8List bytes, String contentType) async {
    expect(contentType, 'audio/mp4');
    _voice.played.add(bytes);
    _durations.add(const Duration(seconds: 12));
  }

  @override
  Future<void> play() async => _playing.add(true);
  @override
  Future<void> pause() async => _playing.add(false);
  @override
  Future<void> seek(Duration position) async => soughtTo = position;
  @override
  Future<void> close() async {}
}

class _Files implements FileChooser {
  @override
  Future<PickedFile?> pick(FileSourceKind source) async =>
      source == FileSourceKind.pdf ? PickedFile('report.pdf', Uint8List.fromList('%PDF-1.7'.codeUnits)) : PickedFile('scan.png', _png);
}

class _Reader implements AnalysisProvider {
  @override
  Future<ScanReport> scan(PickedFile file, Modality modality, String languageCode) async => ScanReport(
    findings: const [ScanFinding('Lungs', 'Clear.', FindingFlag.normal)],
    summary: 'Read as ${modality.name}',
    nextStep: 'None',
  );

  @override
  Future<List<LabReading>> lab(PickedFile file, String languageCode) async => const [
    LabReading(key: 'glucose', name: 'Fasting glucose', value: 130, unit: 'mg/dL', low: 70, high: 99),
  ];
}

Future<void> open(
  WidgetTester tester, {
  String email = 'patient@nabd.test',
  String language = 'en',
  String theme = 'light',
  Size size = const Size(400, 900),
  double scale = 1,
  VoiceService? voice,
  AnalysisService analysis = const AnalysisService(),
}) async {
  await openApp(
    tester,
    clinicSlug: 'nabd',
    size: size,
    scale: scale,
    files: _Files(),
    voice: voice ?? _Voice(),
    analysis: analysis,
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(theme);
    },
  );
  await signInAs(tester, email);
}

Future<void> openChat(WidgetTester tester, String specialty) async {
  await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
  await tap(tester, find.byType(Checkbox));
  await tap(tester, find.text(specialty));
}

/// For pages with a picture that never stops moving, where settling would wait forever.
Future<void> tapMoving(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(prepareFonts);

  group('home', () {
    for (final (language, scale) in [('en', 1.0), ('ar', 1.0), ('en', 1.5), ('ar', 1.5)]) {
      testWidgets('six equal square boxes on a small phone ($language, $scale)', (tester) async {
        await open(tester, language: language, size: const Size(320, 640), scale: scale);
        final boxes = find.descendant(of: find.byType(CareGrid), matching: find.byType(InkWell));
        await tester.scrollUntilVisible(find.byType(CareGrid), 300, scrollable: find.byType(Scrollable).first);
        await settle(tester);
        expect(boxes, findsNWidgets(6));
        final sizes = {for (final e in boxes.evaluate()) e.size!};
        expect(sizes, hasLength(1));
        expect(sizes.single.width, closeTo(sizes.single.height, 0.01));
        final names = [
          for (final t in tester.widgetList<Text>(find.descendant(of: find.byType(CareGrid), matching: find.byType(Text)))) t.data,
        ];
        expect(
          names,
          language == 'en'
              ? ['Dermatology', 'Orthopedics', 'Physiotherapy', 'ENT', 'Internal Medicine', 'Lab Tests & Radiology']
              : ['الجلدية', 'العظام', 'العلاج الطبيعي', 'الأنف والأذن والحنجرة', 'باطنة عامة', 'التحاليل والأشعة'],
        );
      });
    }

    testWidgets('a box opens its doctors, the sixth opens the lab tools, and so does the strip on top', (tester) async {
      await open(tester, size: const Size(400, 2400));
      await tap(tester, find.widgetWithText(InkWell, 'Dermatology'));
      expect(find.text('Dr. Salma Hany'), findsOneWidget);
      expect(find.text('Dr. Sara Nabil'), findsNothing);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.widgetWithText(InkWell, 'Lab Tests & Radiology'));
      expect(find.byType(FeatureTile), findsNWidgets(2));
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Check Your Labs'));
      expect(find.byType(FeatureTile), findsNWidgets(2));
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Your Exercises'));
      expect(find.text('Start camera'), findsOneWidget);
    });
  });

  testWidgets('the hub has four chats, one exercise workspace and two lab tools', (tester) async {
    await open(tester);
    await tap(tester, find.byIcon(Icons.auto_awesome_outlined));
    expect(find.text('RAG AI'), findsNWidgets(4));
    expect(find.text('Camera AI'), findsOneWidget);
    expect(find.text('Vision AI'), findsOneWidget);
    expect(
      [for (final t in tester.widgetList<FeatureTile>(find.byType(FeatureTile))) t.title],
      ['Dermatology', 'Orthopedics', 'Internal Medicine', 'ENT', 'Your Exercises', 'Radiology & Imaging Scans', 'Lab Tests & Results'],
    );
    await tap(tester, find.text('Orthopedics'));
    expect(find.text('Tick this box first, then choose your specialty.'), findsOneWidget);
    await tap(tester, find.byType(Checkbox));
    await tap(tester, find.text('Orthopedics'));
    expect(find.text('Orthopedics'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  group('voice notes', () {
    testWidgets('one is recorded, sent and played in an AI chat', (tester) async {
      final voice = _Voice();
      await open(tester, voice: voice);
      await openChat(tester, 'Dermatology');
      await tester.enterText(find.byType(TextField), 'later');
      await tap(tester, find.byTooltip('Record a voice note'));
      expect(find.byType(VoiceRecorder), findsOneWidget);
      expect(find.byTooltip('Discard recording'), findsOneWidget);
      await tap(tester, find.byTooltip('Stop and send'));
      expect(find.byType(VoiceRecorder), findsNothing);
      expect(find.byType(AudioMessageBubble), findsOneWidget);
      expect(find.text('0:12'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'later', reason: 'typed text waits');
      expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);

      await tap(tester, find.byTooltip('Play voice note'));
      expect(voice.played.single, _m4a, reason: 'the same sound comes back from the server');
      expect(find.byTooltip('Pause voice note'), findsOneWidget);
      voice.players.single.positionsOut.add(const Duration(seconds: 3));
      await tester.pump();
      expect(find.text('0:03 / 0:12'), findsOneWidget);
      tester.widget<Slider>(find.byType(Slider)).onChanged!(6000);
      expect(voice.players.single.soughtTo, const Duration(seconds: 6));
      await tap(tester, find.byTooltip('Pause voice note'));
      expect(find.byTooltip('Play voice note'), findsOneWidget);
    });

    testWidgets('speech-to-text, once connected, sends its text along', (tester) async {
      await open(tester, voice: _Voice(transcriber: (_, language) async => 'My skin itches ($language)'));
      await openChat(tester, 'Dermatology');
      await tap(tester, find.byTooltip('Record a voice note'));
      await tap(tester, find.byTooltip('Stop and send'));
      expect(find.text('My skin itches (en)'), findsOneWidget);
    });

    testWidgets('discarding sends nothing', (tester) async {
      final voice = _Voice();
      await open(tester, voice: voice);
      await openChat(tester, 'ENT');
      await tap(tester, find.byTooltip('Record a voice note'));
      await tap(tester, find.byTooltip('Discard recording'));
      expect(voice.cancelled, 1);
      expect(find.byType(AudioMessageBubble), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('a blocked microphone offers the settings and another try, and a short recording is refused', (tester) async {
      final voice = _Voice()..denies = const ApiFailure(FailureKind.unexpected, code: 'mic.denied');
      await open(tester, voice: voice);
      await openChat(tester, 'ENT');
      await tap(tester, find.byTooltip('Record a voice note'));
      expect(find.textContaining('NABD cannot use the microphone'), findsOneWidget);
      expect(find.text('Open settings'), findsOneWidget);
      voice
        ..denies = null
        ..refuses = const ApiFailure(FailureKind.validation, code: 'voice.short');
      await tap(tester, find.text('Try again'));
      await tap(tester, find.byTooltip('Stop and send'));
      expect(find.textContaining('too short'), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);
      await tap(tester, find.text('Close'));
      expect(find.byType(AudioMessageBubble), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('leaving the app keeps the recording until it is sent', (tester) async {
      await open(tester);
      await openChat(tester, 'ENT');
      await tap(tester, find.byTooltip('Record a voice note'));
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await settle(tester);
      expect(find.text('Ready to send'), findsOneWidget);
      await tap(tester, find.byTooltip('Stop and send'));
      expect(find.byType(AudioMessageBubble), findsOneWidget);
    });

    testWidgets('a doctor sends one to a patient', (tester) async {
      await open(tester, email: 'sara@nabd.test');
      await tap(tester, find.text('Messages').last);
      await tap(tester, find.text('Laila Omar'));
      await tap(tester, find.byTooltip('Record a voice note'));
      await tap(tester, find.byTooltip('Stop and send'));
      expect(find.byType(AudioMessageBubble), findsOneWidget);
      // The demo patient's automatic answer.
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
    });

    test('the type comes from the sound itself, and the length from the name', () {
      final file = PickedFile.voice(_m4a, const Duration(seconds: 75));
      expect((file.name, file.contentType), ('voice-note-75s.m4a', 'audio/mp4'));
      expect(PickedFile.voiceLength(file.name), const Duration(seconds: 75));
      expect(PickedFile.voiceLength('result.pdf'), isNull);
      expect(PickedFile.voice(Uint8List.fromList([0x1A, 0x45, 0xDF, 0xA3, 1]), Duration.zero).contentType, 'audio/webm');
      expect(() => PickedFile.voice(_png, Duration.zero), throwsA(isA<ApiFailure>()));
      expect(() => PickedFile('sound.m4a', _m4a), throwsA(isA<ApiFailure>()), reason: 'only recordings, not chosen files');
    });
  });

  group('exercises', () {
    testWidgets('one is chosen by area, counted to the end, and started again', (tester) async {
      await open(tester);
      await tap(tester, find.text('Your Exercises'));
      expect(find.text('Choose an exercise below to load it here.'), findsOneWidget);
      await tap(tester, find.widgetWithText(ChoiceChip, 'Neck'));
      expect(find.text('Squat'), findsNothing);
      await tap(tester, find.text('Neck tilt'));
      expect(find.text('0/5'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        await tapMoving(tester, find.text('Count a rep'));
      }
      expect(find.text('1/5'), findsOneWidget);
      expect(find.textContaining('Set 2 of 2'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await tapMoving(tester, find.text('Count a rep'));
      }
      expect(find.text('Well done. You finished this exercise.'), findsOneWidget);
      await tap(tester, find.text('Start again'));
      expect(find.text('0/5'), findsOneWidget);
    });

    testWidgets('the camera starts and stops only when asked', (tester) async {
      await open(tester);
      await tap(tester, find.text('Your Exercises'));
      await tapMoving(tester, find.text('Start camera'));
      expect(find.text('Sample motion, not your camera'), findsOneWidget);
      await tapMoving(tester, find.text('Stop camera'));
      await settle(tester);
      expect(find.text('Start camera'), findsOneWidget);
    });

    test('every area has exercises in both languages', () {
      for (final area in BodyArea.values) {
        expect(exerciseLibrary.where((e) => e.area == area), isNotEmpty, reason: area.name);
      }
      expect(exerciseLibrary.map((e) => e.key).toSet(), hasLength(exerciseLibrary.length));
      expect(exerciseLibrary.every((e) => e.name.ar.isNotEmpty && e.cues.every((c) => c.ar.isNotEmpty)), isTrue);
    });
  });

  group('labs', () {
    Future<void> openTool(WidgetTester tester, String name) async {
      await tap(tester, find.text('Check Your Labs'));
      await tap(tester, find.text(name));
    }

    testWidgets('a scan is never read without an endpoint, and goes to a doctor', (tester) async {
      await open(tester);
      await openTool(tester, 'Radiology & Imaging Scans');
      await tap(tester, find.text('Show a sample report'));
      expect(find.textContaining('SAMPLE ONLY'), findsOneWidget);
      await tap(tester, find.text('MRI'));
      await tap(tester, find.text('Take a photo or choose a file'));
      await tap(tester, find.byIcon(Icons.photo_outlined));
      expect(find.byType(Image), findsWidgets);
      expect(find.textContaining('SAMPLE ONLY'), findsNothing);
      await tap(tester, find.text('Analyze with AI'));
      expect(find.textContaining('nothing was analysed'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(3));
      await tap(tester, find.byType(DropdownButtonFormField<String>));
      await tap(tester, find.text('Orthopedics').last);
      await tap(tester, find.text('Send to doctor'));
      expect(find.textContaining('Sent to the doctor for review'), findsOneWidget);
      // The demo doctor's comment.
      await tester.pump(const Duration(seconds: 10));
      await settle(tester);
    });

    testWidgets('with an endpoint its findings are shown', (tester) async {
      await open(tester, analysis: AnalysisService(_Reader()));
      await openTool(tester, 'Radiology & Imaging Scans');
      await tap(tester, find.text('Take a photo or choose a file'));
      await tap(tester, find.byIcon(Icons.photo_outlined));
      await tap(tester, find.text('Analyze with AI'));
      expect(find.text('Lungs: Clear.'), findsOneWidget);
      expect(find.text('Read as xray'), findsOneWidget);
    });

    testWidgets('typed values are flagged and explained', (tester) async {
      await open(tester);
      await openTool(tester, 'Lab Tests & Results');
      await tap(tester, find.text('Type the values'));
      await tap(tester, find.text('Add result'));
      expect(find.text('Enter a number'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '٩٫٥');
      await tap(tester, find.text('Add result'));
      expect(find.text('Low'), findsOneWidget);
      expect(find.text('Outside the range: 1 of 1 results.'), findsOneWidget);
      expect(find.textContaining('carries oxygen in the blood'), findsOneWidget);
      await tap(tester, find.byTooltip('Remove Hemoglobin'));
      expect(find.textContaining('No results yet'), findsOneWidget);
    });

    testWidgets('a report is read only by an endpoint', (tester) async {
      for (final analysis in [const AnalysisService(), AnalysisService(_Reader())]) {
        await open(tester, analysis: analysis);
        await openTool(tester, 'Lab Tests & Results');
        await tap(tester, find.text('Take a photo or choose a file'));
        await tap(tester, find.byIcon(Icons.picture_as_pdf_outlined));
        await tap(tester, find.text('Read the report'));
        final isConnected = analysis.provider != null;
        expect(find.textContaining('not connected yet'), isConnected ? findsNothing : findsOneWidget);
        expect(find.text('High'), isConnected ? findsOneWidget : findsNothing);
      }
    });

    test('the ends of a range are normal', () {
      expect(flagOf(12, 12, 17), LabFlag.normal);
      expect(flagOf(17, 12, 17), LabFlag.normal);
      expect(flagOf(17.1, 12, 17), LabFlag.high);
      expect(flagOf(5.6, null, 5.6), LabFlag.normal);
      expect(flagOf(39, 40, null), LabFlag.low);
      expect(flagOf(1, null, null), LabFlag.noRange);
      expect(labTests.every((t) => flagOf((t.low ?? t.high)!, t.low, t.high) == LabFlag.normal), isTrue);
    });
  });

  for (final (language, theme) in [('en', 'dark'), ('ar', 'light')]) {
    testWidgets('every new page fits a small phone with large text, and a tablet ($language, $theme)', (tester) async {
      for (final (size, scale) in [(const Size(320, 640), 1.5), (const Size(1024, 768), 1.0)]) {
        await open(tester, language: language, theme: theme, size: size, scale: scale);
        await tap(tester, find.byIcon(Icons.fitness_center));
        await tap(tester, find.text(language == 'en' ? 'Squat' : 'سكوات'));
        await tap(tester, find.byType(BackButton));
        await tap(tester, find.byIcon(Icons.biotech_outlined));
        await tap(tester, find.byIcon(Icons.document_scanner_outlined).first);
        await tap(tester, find.byIcon(Icons.add_a_photo_outlined));
        await tap(tester, find.byIcon(Icons.photo_outlined));
        await tap(tester, find.byIcon(Icons.auto_awesome));
        await tap(tester, find.byType(BackButton));
        await tap(tester, find.byIcon(Icons.science_outlined));
        await tap(tester, find.byType(ChoiceChip).last);
        await tester.enterText(find.byType(TextFormField).first, '20');
        await tap(tester, find.byIcon(Icons.add));
        await tap(tester, find.byType(BackButton));
        await tap(tester, find.byType(BackButton));
        await openChat(tester, language == 'en' ? 'Internal Medicine' : 'باطنة عامة');
        await tap(tester, find.byIcon(Icons.mic_none));
        await tap(tester, find.byIcon(Icons.send));
        expect(find.byType(AudioMessageBubble), findsOneWidget);
        await tap(tester, find.byIcon(Icons.play_arrow));
        expect(tester.takeException(), isNull);
      }
    });
  }
}
