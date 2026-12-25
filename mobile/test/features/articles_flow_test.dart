import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/contracts/clinic_dtos.dart';
import 'package:nabd_mobile/core/links.dart';
import 'package:nabd_mobile/core/network/demo/demo_care.dart';
import 'package:nabd_mobile/features/articles/presentation/article_widgets.dart';
import 'package:nabd_mobile/features/clinic/data/clinic_hours.dart';

import '../harness.dart';
import 'review_flow_test.dart' show signInAs;

Future<void> openAs(WidgetTester tester, {String language = 'en', bool dark = false, double scale = 1}) async {
  await openApp(
    tester,
    clinicSlug: 'nabd',
    scale: scale,
    before: (s) async {
      await s.setLanguage(language);
      await s.setTheme(dark ? 'dark' : 'light');
    },
  );
  await signInAs(tester, 'patient@nabd.test');
}

Future<void> openBranches(WidgetTester tester) async {
  await tap(tester, find.byIcon(Icons.account_circle_outlined));
  await tap(tester, find.byIcon(Icons.location_on_outlined));
}

DoctorDto doctor(List<(String branch, String day, String from, String to)> hours, {bool isActive = true}) => DoctorDto.fromJson({
  ...DemoCare.demoDoctors().first,
  'isActive': isActive,
  'schedules': [
    for (final (branch, day, from, to) in hours)
      {'id': 's', 'branchId': branch, 'day': day, 'startTime': from, 'endTime': to, 'slotMinutes': 30},
  ],
});

void main() {
  setUpAll(prepareFonts);

  test('branch hours join what overlaps, keep breaks, and group equal days', () {
    final hours = weeklyHours([
      doctor([('b1', 'monday', '10:00', '14:00'), ('b1', 'saturday', '09:00', '12:00'), ('b2', 'friday', '10:00', '12:00')]),
      doctor([('b1', 'monday', '13:00', '18:00'), ('b1', 'saturday', '17:00', '20:00'), ('b1', 'tuesday', '10:00', '18:00')]),
      doctor([('b1', 'sunday', '08:00', '09:00')], isActive: false),
    ], 'b1');
    expect(hours.map((h) => h.weekdays), [
      [DateTime.saturday],
      [DateTime.monday, DateTime.tuesday],
    ]);
    expect(hours.map((h) => h.times), [
      [(540, 720), (1020, 1200)],
      [(600, 1080)],
    ]);
  });

  test('WhatsApp gets a number with its country code', () {
    String path(String phone) => whatsAppLink(phone, 'Hi & bye').path;
    expect(path('0100 000 0000'), '/201000000000');
    expect(path('+20 100 000 0000'), '/201000000000');
    expect(path('00201000000000'), '/201000000000');
    expect(path('+966 50 000 0000'), '/966500000000');
    expect(whatsAppLink('+201', 'Hi & bye').queryParameters, {'text': 'Hi & bye'});
  });

  testWidgets('articles are filtered by topic and read', (tester) async {
    await openAs(tester);
    await tester.scrollUntilVisible(find.text('Health articles'), 200, scrollable: find.byType(Scrollable).first);
    final more = find.descendant(
      of: find.ancestor(of: find.text('Health articles'), matching: find.byType(Row)).first,
      matching: find.text('See more'),
    );
    await tap(tester, more);
    await tap(tester, find.widgetWithText(ChoiceChip, 'Preventive care'));
    expect(find.byType(ArticleCard), findsOneWidget);
    await tap(tester, find.text('Simple habits for better sleep'));
    expect(find.textContaining('Keep your room dark'), findsOneWidget);
    expect(find.textContaining('does not replace a visit'), findsOneWidget);
  });

  testWidgets('a branch shows its hours, and can be called or opened on the map', (tester) async {
    final opened = <String>[];
    var works = true;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') opened.add('${(call.arguments as Map)['url']}');
      return works;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));

    await openAs(tester);
    await openBranches(tester);
    expect(find.textContaining('Sunday, Monday, Tuesday, Wednesday: 10:00 – 18:00'), findsOneWidget);
    await tap(tester, find.widgetWithText(ActionChip, 'Call').first);
    await tap(tester, find.widgetWithText(ActionChip, 'Directions').first);
    works = false;
    await tap(tester, find.widgetWithText(ActionChip, 'WhatsApp').first);
    expect(find.text('Could not open the link.'), findsOneWidget);
    expect(opened.first, 'tel:0220000001');
    expect(opened[1], contains('Nasr+City'));
    expect(opened.last, startsWith('https://wa.me/20220000001?text='));
  });

  for (final language in ['en', 'ar']) {
    for (final dark in [true, false]) {
      testWidgets('articles and branches fit a small phone with large text ($language, ${dark ? 'dark' : 'light'})', (tester) async {
        await openAs(tester, language: language, dark: dark, scale: 1.5);
        await tester.scrollUntilVisible(
          find.text(language == 'en' ? 'Health articles' : 'مقالات صحية'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tap(tester, find.byType(ArticleCard).first);
        expect(find.byType(ArticleCover), findsOneWidget);
        await tap(tester, find.byType(BackButton));
        expect(find.byType(ChoiceChip), findsWidgets);
        await tap(tester, find.byType(BackButton));
        await openBranches(tester);
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
        await settle(tester);
        expect(find.text('WhatsApp'), findsWidgets);
      });
    }
  }
}
