import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/time/clinic_time.dart';

void main() {
  setUpAll(initializeDates);
  final cairo = ClinicTime('Africa/Cairo');

  test('follows summer time in Egypt', () {
    expect(cairo.time(DateTime.utc(2026, 12, 24, 10)), '12:00');
    expect(cairo.time(DateTime.utc(2026, 7, 1, 10)), '13:00');
    expect(cairo.toUtc(2026, 7, 1, 13), DateTime.utc(2026, 7, 1, 10));
    expect(cairo.toUtc(2026, 12, 24, 12), DateTime.utc(2026, 12, 24, 10));
  });

  test('uses the clinic day, also after midnight there', () {
    final late = DateTime.utc(2026, 12, 24, 22, 30);
    expect(cairo.dayKey(late), '2026-12-25');
    expect(cairo.day(late, 'en'), 'Friday 25 December');
    expect(cairo.day(late, 'ar'), 'الجمعة 25 ديسمبر');
  });

  test('an unknown zone name falls back to Cairo', () {
    expect(ClinicTime('Egypt Standard Time').time(DateTime.utc(2026, 12, 24, 10)), '12:00');
  });
}
