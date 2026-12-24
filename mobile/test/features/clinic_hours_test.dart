import 'package:flutter_test/flutter_test.dart';
import 'package:nabd_mobile/core/contracts/clinic_dtos.dart';
import 'package:nabd_mobile/core/time/clinic_time.dart';
import 'package:nabd_mobile/features/clinic/data/clinic_hours.dart';

DoctorDto doctor(List<(String, String, String)> hours, {bool isActive = true}) => DoctorDto.fromJson({
  'id': 'd',
  'nameEn': 'D',
  'nameAr': 'D',
  'titleEn': '',
  'titleAr': '',
  'bioEn': '',
  'bioAr': '',
  'years': 1,
  'fee': 1,
  'currency': 'EGP',
  'isActive': isActive,
  'specialtyKeys': ['ent'],
  'schedules': [
    for (final (day, start, end) in hours) {'id': 's', 'branchId': 'b', 'day': day, 'startTime': start, 'endTime': end, 'slotMinutes': 30},
  ],
});

void main() {
  setUpAll(initializeDates);

  // Cairo is UTC+2 in winter and UTC+3 in summer. 4 January 2027 is a Monday.
  ClinicHours at(DateTime now, List<DoctorDto> doctors) => ClinicHours.at(now, doctors, ClinicTime('Africa/Cairo'));

  test('open during the hours, until the last doctor leaves', () {
    final hours = at(DateTime.utc(2027, 1, 4, 9), [
      doctor([('monday', '10:00', '14:00')]),
      doctor([('monday', '10:00', '18:00')]),
    ]);
    expect(hours.isOpen, isTrue);
    expect(hours.openUntil, DateTime.utc(2027, 1, 4, 16));
  });

  test('at 2 a.m. it is closed, and opens the same morning', () {
    final hours = at(DateTime.utc(2027, 1, 4), [
      doctor([('monday', '10:00', '14:00'), ('sunday', '10:00', '18:00')]),
    ]);
    expect((hours.isOpen, hours.nextOpening), (false, DateTime.utc(2027, 1, 4, 8)));
  });

  test('the end is not open any more, and the next opening may be a week away', () {
    final hours = at(DateTime.utc(2027, 1, 4, 12), [
      doctor([('monday', '10:00', '14:00')]),
    ]);
    expect((hours.isOpen, hours.nextOpening), (false, DateTime.utc(2027, 1, 11, 8)));
  });

  test('summer time moves the hours', () {
    // 5 July 2027 is a Monday.
    expect(
      at(DateTime.utc(2027, 7, 5, 7, 30), [
        doctor([('monday', '10:00', '14:00')]),
      ]).isOpen,
      isTrue,
    );
  });

  test('no hours, or only an inactive doctor, means nothing is known to open', () {
    for (final doctors in [
      <DoctorDto>[],
      [doctor([])],
      [
        doctor([('monday', '10:00', '14:00')], isActive: false),
      ],
    ]) {
      final hours = at(DateTime.utc(2027, 1, 4, 9), doctors);
      expect((hours.isOpen, hours.nextOpening), (false, null));
    }
  });
}
