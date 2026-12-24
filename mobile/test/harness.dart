import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/app/app.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/files/picked_file.dart';
import 'package:nabd_mobile/core/network/demo/demo_backend.dart';
import 'package:nabd_mobile/core/storage/local_store.dart';
import 'package:nabd_mobile/core/time/clinic_time.dart';
import 'package:nabd_mobile/core/voice/voice_service.dart';
import 'package:nabd_mobile/core/widgets/forms.dart';
import 'package:nabd_mobile/features/labs/data/analysis_service.dart';

import 'support.dart';

Future<void> prepareFonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  await initializeDates();
}

/// Opens the app on demo data with the real fonts, so sizes and overflow checks are real.
Future<LocalStore> openApp(
  WidgetTester tester, {
  Future<void> Function(LocalStore store)? before,
  LocalStore? store,
  String clinicSlug = '',
  Size size = const Size(320, 640),
  double scale = 1,
  FileChooser files = const FileChooser(),
  VoiceService voice = const VoiceService(),
  AnalysisService analysis = const AnalysisService(),
  DemoBackend? demoBackend,
  bool showsWelcome = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final used = store ?? (await tester.runAsync(memoryStore))!;
  if (!showsWelcome) await tester.runAsync(used.setWelcomeSeen);
  if (before != null) await tester.runAsync(() => before(used));
  await tester.pumpWidget(
    NabdApp(
      key: UniqueKey(),
      files: files,
      voice: voice,
      analysis: analysis,
      services: AppServices.create(AppConfig(clinicSlug: clinicSlug), used, demoBackend: demoBackend ?? DemoBackend()),
    ),
  );
  await tester.runAsync(GoogleFonts.pendingFonts);
  await settle(tester);
  return used;
}

/// Lets a demo answer arrive and its screen finish.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 700));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

/// A field by the label in it or above it.
Finder field(String label) {
  final above = find.widgetWithText(LabeledField, label);
  return above.evaluate().isEmpty
      ? find.widgetWithText(TextFormField, label)
      : find.descendant(of: above, matching: find.byType(TextFormField));
}

Color textColor(WidgetTester tester, Finder text) => tester
    .renderObject<RenderParagraph>(find.descendant(of: text, matching: find.byType(RichText), matchRoot: true).last)
    .text
    .style!
    .color!;
