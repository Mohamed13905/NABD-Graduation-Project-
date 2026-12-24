import 'demo_booking.dart';
import 'demo_care.dart';
import 'demo_physio.dart';

/// The patients each demo doctor may open.
class DemoPatients {
  DemoPatients(this._booking, this._physio);

  static const demoPatient = '00000000-0000-0000-0000-000000000201';

  final DemoBooking _booking;
  final DemoPhysio _physio;

  Map<String, (String, String)> _of(Map<String, Object?> doctor) => doctor['canUsePhysicalTherapy'] == true
      ? _physio.patients()
      : {
          demoPatient: ('Sara Atef', 'ساره عاطف'),
          'seed-1': ('Hany Samir', 'هاني سمير'),
          'seed-2': ('Laila Omar', 'ليلى عمر'),
          for (final a in _booking.booked.where((a) => a['doctorId'] == doctor['doctorId']))
            '${a['patientId']}': ('${a['patientNameEn']}', '${a['patientNameAr']}'),
        };

  DemoAnswer? answer(String method, List<String> path, Map<String, dynamic> query, Map<String, Object?> user) {
    if (path.first != 'patients' || user['role'] != 'doctor') return null;
    final all = _of(user);
    switch ((method, path)) {
      case ('GET', ['patients']):
        final search = '${query['search'] ?? ''}'.toLowerCase();
        final found = [
          for (final MapEntry(:key, :value) in all.entries)
            if ('${value.$1} ${value.$2}'.toLowerCase().contains(search)) {'id': key, 'nameEn': value.$1, 'nameAr': value.$2},
        ];
        return (200, {'items': found, 'total': found.length});
      case ('GET', ['patients', final id]) when all.containsKey(id):
        final (en, ar) = all[id]!;
        final isHany = id == 'seed-1';
        return (
          200,
          {
            'id': id,
            'nameEn': en,
            'nameAr': ar,
            ..._booking.profileOf(id),
            if (isHany) ...{
              'dateOfBirth': '1975-03-12',
              'gender': 'male',
              'bloodType': 'O+',
              'allergies': ['Demo penicillin'],
              'chronic': ['Demo hypertension'],
            },
          },
        );
      default:
        return (404, {'status': 404, 'code': 'patient.not_found'});
    }
  }
}
