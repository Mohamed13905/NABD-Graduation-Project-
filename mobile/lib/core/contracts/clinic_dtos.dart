import 'enums.dart';
import 'json.dart';

/// `GET /clinic`: the clinic's name, contact details and branding.
class ClinicDto {
  ClinicDto.fromJson(this.json)
    : slug = json.read('slug'),
      name = json.text('name'),
      contactEmail = json.read('contactEmail'),
      contactPhone = json.read('contactPhone'),
      timeZoneId = json.read('timeZoneId'),
      logoUrl = json.read('logoUrl'),
      primaryColor = json.read('primaryColor'),
      secondaryColor = json.read('secondaryColor'),
      theme = json.read('theme'),
      language = json.read('language');

  /// As received, for the offline copy.
  final Json json;
  final String slug;
  final LocalizedText name;
  final String contactEmail;
  final String contactPhone;
  final String timeZoneId;
  final String? logoUrl;

  /// Like #0B8FAC.
  final String primaryColor;
  final String secondaryColor;

  /// `light` or `dark`: the clinic's default, until the user chooses.
  final String theme;

  /// `ar` or `en`: the clinic's default, until the user chooses.
  final String language;
}

/// `GET /specialties`. Requests name a specialty by [key], not by [id].
class SpecialtyDto {
  SpecialtyDto.fromJson(Json j)
    : id = j.read('id'),
      key = j.read('key'),
      name = j.text('name'),
      description = j.text('description'),
      icon = j.read('icon'),
      module = parseWire(SpecialtyModule.values, j.read('module')),
      isActive = j.read('isActive'),
      isBookable = j.read('isBookable'),
      aiEnabled = j.read('aiEnabled');

  final String id;
  final String key;
  final LocalizedText name;
  final LocalizedText description;
  final String icon;
  final SpecialtyModule module;
  final bool isActive;
  final bool isBookable;
  final bool aiEnabled;
}

/// `GET /branches`.
class BranchDto {
  BranchDto.fromJson(Json j)
    : id = j.read('id'),
      name = j.text('name'),
      address = j.text('address'),
      phone = j.read('phone'),
      isActive = j.read('isActive');

  final String id;
  final LocalizedText name;
  final LocalizedText address;
  final String phone;
  final bool isActive;
}

/// Weekly working hours at one branch, on the clinic's own clock.
class ScheduleDto {
  ScheduleDto.fromJson(Json j)
    : branchId = j.read('branchId'),
      weekday = _days.indexOf(j.read('day')) + 1,
      start = _minutes(j.read('startTime')),
      end = _minutes(j.read('endTime')) {
    if (weekday == 0) throw FormatException('Unknown day "${j['day']}"');
  }

  static const _days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];

  static int _minutes(String time) {
    final parts = time.split(':').map(int.parse).toList();
    return parts[0] * 60 + parts[1];
  }

  final String branchId;

  /// As in [DateTime.weekday]: 1 is Monday.
  final int weekday;

  /// Minutes after midnight.
  final int start;
  final int end;
}

/// `GET /doctors?specialtyKey=`. Free times for booking come from the slots endpoint.
class DoctorDto {
  DoctorDto.fromJson(Json j)
    : id = j.read('id'),
      name = j.text('name'),
      title = j.text('title'),
      bio = j.text('bio'),
      years = j.read('years'),
      fee = j.decimal('fee'),
      currency = j.read('currency'),
      isActive = j.read('isActive'),
      specialtyKeys = j.strings('specialtyKeys'),
      schedules = j.objects('schedules', ScheduleDto.fromJson);

  final String id;
  final LocalizedText name;
  final LocalizedText title;
  final LocalizedText bio;
  final int years;
  final double fee;
  final String currency;
  final bool isActive;
  final List<String> specialtyKeys;
  final List<ScheduleDto> schedules;
}
