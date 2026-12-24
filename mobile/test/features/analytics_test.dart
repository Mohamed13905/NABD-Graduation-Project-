import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nabd_mobile/core/config/app_config.dart';
import 'package:nabd_mobile/core/contracts/stats_dtos.dart';
import 'package:nabd_mobile/core/network/api_client.dart';
import 'package:nabd_mobile/core/session/session_manager.dart';
import 'package:nabd_mobile/core/time/clinic_time.dart';
import 'package:nabd_mobile/features/analytics/data/analytics_repository.dart';
import 'package:nabd_mobile/features/analytics/presentation/figures.dart';

import '../harness.dart';
import '../support.dart';
import 'review_flow_test.dart' show signInAs;

Map<String, Object?> visit(String startsAt, String status) => {
  'id': startsAt,
  'patientId': 'p',
  'patientNameEn': 'P',
  'patientNameAr': 'P',
  'doctorId': 'd',
  'doctorNameEn': 'D',
  'doctorNameAr': 'D',
  'specialtyKey': 'ent',
  'branchId': 'b',
  'branchNameEn': 'B',
  'branchNameAr': 'B',
  'startsAt': startsAt,
  'endsAt': startsAt,
  'status': status,
  'fee': 400,
  'currency': 'EGP',
  'holdExpiresAt': null,
  'conversationId': null,
};

void main() {
  setUpAll(prepareFonts);

  group('AnalyticsRepository', () {
    late FakeServer server;
    late AnalyticsRepository analytics;
    final clock = ClinicTime('Africa/Cairo');
    // Already the 25th in Cairo.
    final now = DateTime.utc(2026, 12, 24, 23);

    setUp(() async {
      server = FakeServer((_) async => reply(200, <Object>[]));
      final store = await memoryStore();
      analytics = AnalyticsRepository(
        createApiClient(const AppConfig(apiBaseUrl: 'http://test/api'), store, SessionManager(store), adapter: server),
      );
    });

    test('a doctor’s visits are counted on the clinic’s days, as the server counts them', () async {
      server.answer = (_) async => reply(200, [
        visit('2026-12-23T09:00:00Z', 'completed'),
        visit('2026-12-23T10:00:00Z', 'no_show'),
        visit('2026-12-23T11:00:00Z', 'expired'),
        // After midnight in Cairo, so the 24th.
        visit('2026-12-23T22:30:00Z', 'cancelled'),
        visit('2026-12-25T09:00:00Z', 'confirmed'),
      ]);
      final days = await analytics.own(clock, 7, now: now);
      expect(server.requests.single.queryParameters, {'from': '2026-12-19', 'to': '2026-12-25'});
      expect(days.map((d) => d.total), [0, 0, 0, 0, 2, 1, 1]);
      final sum = DayStatsDto.sum(days);
      expect((sum.attended, sum.noShow, sum.cancelled, sum.noShowPercent), (1, 1, 1, 50));
    });

    test('the clinic’s days come from the server', () async {
      server.answer = (_) async => reply(200, [
        {'date': '2026-12-25', 'total': 3, 'attended': 2, 'noShow': 0, 'cancelled': 1, 'revenue': 850.5},
      ]);
      final day = (await analytics.clinic(clock, 90, now: now)).single;
      expect((day.date, day.revenue, day.noShowPercent), (DateTime.utc(2026, 12, 25), 850.5, 0));
      expect(server.requests.single.queryParameters, {'from': '2026-09-27', 'to': '2026-12-25'});
    });

    test('only a Power BI address is opened', () async {
      Future<Uri?> report(String? url) {
        server.answer = (_) async => reply(200, {'url': url});
        return analytics.report();
      }

      expect(await report('https://app.powerbi.com/view?r=abc'), Uri.parse('https://app.powerbi.com/view?r=abc'));
      for (final bad in [
        null,
        '',
        'http://app.powerbi.com/view?r=abc',
        'https://app.powerbi.com.evil.test/',
        'https://app.powerbi.com@evil.test/',
        'https://x@app.powerbi.com/',
        'javascript:alert(1)',
      ]) {
        expect(await report(bad), isNull, reason: '$bad');
      }
    });
  });

  test('a long period is shown in whole weeks that lose no visit', () {
    final days = [for (var i = 0; i < 60; i++) DayStatsDto(date: DateTime.utc(2026, 11).add(Duration(days: i)), total: 1)];
    final bars = VisitsChart.bars(days);
    expect(bars.map((b) => b.total), [4, for (var i = 0; i < 8; i++) 7]);
    expect(bars.last.date, days[53].date);
    expect(VisitsChart.bars(days.take(30).toList()), hasLength(30));
  });

  for (final en in [true, false]) {
    for (final dark in [true, false]) {
      testWidgets('figures fit a small phone with large text (${en ? 'en' : 'ar'}, ${dark ? 'dark' : 'light'})', (tester) async {
        await openApp(
          tester,
          clinicSlug: 'nabd',
          scale: 1.5,
          before: (s) async {
            await s.setLanguage(en ? 'en' : 'ar');
            await s.setTheme(dark ? 'dark' : 'light');
          },
        );
        final list = find.byType(Scrollable).last;
        await signInAs(tester, 'sara@nabd.test');
        await tester.scrollUntilVisible(find.byIcon(Icons.bar_chart), 100, scrollable: find.byType(Scrollable).first);
        await tap(tester, find.byIcon(Icons.bar_chart));
        for (final n in [0, 2, 1]) {
          await tap(tester, find.byType(ChoiceChip).at(n));
          expect(find.byType(KpiGrid), findsOneWidget);
        }
        final numbers = find.text(en ? 'Show the numbers' : 'عرض الأرقام');
        await tester.scrollUntilVisible(numbers, 200, scrollable: list);
        await tap(tester, numbers);
        await tester.drag(list, const Offset(0, -1500));
        await settle(tester);
      });
    }
  }

  testWidgets('an admin sees revenue, and that the report is missing', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', size: const Size(400, 1600), before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'admin@nabd.test');
    await tap(tester, find.byIcon(Icons.bar_chart));
    expect(find.text('Revenue'), findsOneWidget);
    expect(find.textContaining('EGP'), findsOneWidget);
    expect(find.textContaining('Not set up yet'), findsOneWidget);
  });

  testWidgets('a doctor sees neither revenue nor the report, and a tap reads a bar', (tester) async {
    await openApp(tester, clinicSlug: 'nabd', size: const Size(400, 1600), before: (s) => s.setLanguage('en'));
    await signInAs(tester, 'sara@nabd.test');
    await tap(tester, find.byIcon(Icons.bar_chart));
    expect(find.text('Revenue'), findsNothing);
    expect(find.text('Power BI report'), findsNothing);
    final bars = find.descendant(of: find.byType(VisitsChart), matching: find.byType(Tooltip));
    expect(bars, findsNWidgets(30));
    await tester.tap(bars.last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining(RegExp(r'\d+ \w+\n(No|\d+) visits?')), findsOneWidget);
    await wait(tester);
  });
}

Future<void> wait(WidgetTester tester) => tester.pump(const Duration(seconds: 5));
