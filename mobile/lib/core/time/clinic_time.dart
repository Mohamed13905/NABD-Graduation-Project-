import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_10y.dart' as data;
import 'package:timezone/timezone.dart' as tz;

/// Loads day and month names. Arabic dates use the digits 0-9, as on the web, so they match times and prices.
Future<void> initializeDates() async {
  await initializeDateFormatting();
  DateFormat.useNativeDigitsByDefaultFor('ar', false);
}

/// Converts between the server's UTC times and the clinic's own clock.
///
/// Visits are shown in the clinic's time zone, not the phone's. They are the same for a patient in Egypt,
/// and a patient abroad still sees the hour to arrive at. Chat times use [DateTime.toLocal].
class ClinicTime {
  ClinicTime(String timeZoneId) : _zone = _find(timeZoneId);

  static bool _loaded = false;
  final tz.Location _zone;

  static tz.Location _find(String id) {
    if (!_loaded) {
      data.initializeTimeZones();
      _loaded = true;
    }
    // The server also accepts Windows zone names, which this list does not have. Cairo is the server's own default.
    return tz.timeZoneDatabase.locations[id] ?? tz.getLocation('Africa/Cairo');
  }

  DateTime toClinic(DateTime time) => tz.TZDateTime.from(time.toUtc(), _zone);

  /// The UTC time of an hour on the clinic's clock.
  DateTime toUtc(int year, int month, int day, [int hour = 0, int minute = 0]) =>
      DateTime.fromMillisecondsSinceEpoch(tz.TZDateTime(_zone, year, month, day, hour, minute).millisecondsSinceEpoch, isUtc: true);

  /// The clinic's day as `2026-12-24`, for `date=` in requests.
  String dayKey(DateTime time) => DateFormat('yyyy-MM-dd', 'en').format(toClinic(time));

  /// Like "Thursday 24 December".
  String day(DateTime time, String languageCode) => DateFormat('EEEE d MMMM', languageCode).format(toClinic(time));

  /// Like "14:30".
  String time(DateTime time) => DateFormat('HH:mm', 'en').format(toClinic(time));

  /// Whether the phone shows another hour than the clinic, so the screen can say so.
  bool differsFromPhone(DateTime time) => toClinic(time).timeZoneOffset != time.toLocal().timeZoneOffset;
}

/// A calendar day as it is, like `2026-12-24`, never moved by a time zone.
String isoDay(DateTime day) => day.toIso8601String().substring(0, 10);
