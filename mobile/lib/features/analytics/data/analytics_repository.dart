import '../../../core/contracts/booking_dtos.dart';
import '../../../core/contracts/json.dart';
import '../../../core/contracts/stats_dtos.dart';
import '../../../core/network/api_client.dart';
import '../../../core/time/clinic_time.dart';

/// Figures for doctors and admins. The server lets doctors read only their own visits,
/// and keeps the clinic's totals and the Power BI report for admins.
class AnalyticsRepository {
  AnalyticsRepository(this._api);

  final ApiClient _api;

  /// The doctor's own visits on each of the last [days] days, today included. The server allows 62.
  Future<List<DayStatsDto>> own(ClinicTime clock, int days, {DateTime? now}) async {
    final dates = _dates(clock, days, now);
    final visits = await _api.get('/appointments', (j) => parseList(j, AppointmentDto.fromJson), query: _range(dates));
    final byDay = <String, List<AppointmentDto>>{};
    for (final v in visits) {
      byDay.putIfAbsent(clock.dayKey(v.startsAt), () => []).add(v);
    }
    return [for (final d in dates) DayStatsDto.of(d, byDay[_key(d)] ?? const [])];
  }

  /// The whole clinic, for admins only. The server returns empty days too, and allows a year.
  Future<List<DayStatsDto>> clinic(ClinicTime clock, int days, {DateTime? now}) =>
      _api.get('/admin/stats', (j) => parseList(j, DayStatsDto.fromJson), query: _range(_dates(clock, days, now)));

  /// The report's address, for admins only. Null until an admin saves one on the website.
  Future<Uri?> report() async {
    final url = await _api.get('/admin/power-bi', (j) => (j as Json).read<String?>('url'));
    final uri = Uri.tryParse(url ?? '');
    return uri != null && isReportPage(uri) ? uri : null;
  }

  static List<DateTime> _dates(ClinicTime clock, int days, DateTime? now) {
    final today = DateTime.parse('${clock.dayKey(now ?? DateTime.now())}T00:00:00Z');
    return [for (var i = days - 1; i >= 0; i--) today.subtract(Duration(days: i))];
  }

  static Map<String, String> _range(List<DateTime> dates) => {'from': _key(dates.first), 'to': _key(dates.last)};

  static String _key(DateTime date) => date.toIso8601String().substring(0, 10);
}

/// Only Power BI's own site opens, whatever was saved. The server checks the same.
bool isReportPage(Uri uri) => uri.scheme == 'https' && uri.host == 'app.powerbi.com' && uri.userInfo.isEmpty && uri.port == 443;
