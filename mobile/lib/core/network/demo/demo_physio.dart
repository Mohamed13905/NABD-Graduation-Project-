import 'demo_booking.dart';
import 'demo_care.dart';

/// Demo exercises. A patient's first physical therapy booking brings them three exercises, so there is something to try.
class DemoPhysio {
  DemoPhysio(this._booking);

  final DemoBooking _booking;
  final _names = {'seed-3': ('Karim Fathy', 'كريم فتحي')};
  late final _plans = [_plan('seed-3', 'knee_extension', 3, 10)];
  late final _sessions = [
    _session(_plans.first, {'setsDone': 3, 'repsDone': 28, 'painLevel': 3, 'engine': 'media_pipe_pose'}, formScore: 82, hoursAgo: 4),
  ];
  int _next = 8000;

  static const _exercises = [
    ('knee_extension', 'Knee extension', 'فرد الركبة', 'right_knee', 90, 180, _knee),
    ('neck_tilt', 'Neck tilt', 'ميل الرقبة', null, null, null, _neck),
    ('shoulder_raise', 'Shoulder raise', 'رفع الكتف', 'right_shoulder', 10, 90, _shoulder),
    ('squat', 'Squat', 'سكوات', 'right_knee', 70, 170, _squat),
  ];
  static const _knee = (
    'Sit on a chair and straighten one knee fully, hold for a moment, then lower it.',
    'اجلس على كرسي وافرد ركبتك تمامًا، اثبت لحظة، ثم أنزلها.',
  );
  static const _neck = (
    'Tilt your head slowly towards one shoulder, hold, then return to the centre.',
    'أمِل رأسك ببطء نحو أحد كتفيك، اثبت، ثم عد إلى المنتصف.',
  );
  static const _shoulder = (
    'Stand straight and raise your arm to the side up to shoulder level, then lower it slowly.',
    'قف مستقيمًا وارفع ذراعك إلى الجانب حتى مستوى الكتف، ثم أنزلها ببطء.',
  );
  static const _squat = (
    'Keep your back straight and bend your knees as if sitting on a chair, then stand up.',
    'حافظ على استقامة ظهرك واثنِ ركبتيك كأنك تجلس على كرسي، ثم قف.',
  );

  String _id() => '00000000-0000-0000-0004-${'${_next++}'.padLeft(12, '0')}';

  static DemoAnswer _problem(int status, String code) => (status, {'status': status, 'code': code});

  Map<String, Object?> _plan(String patientId, String key, int sets, int reps) => {
    'id': _id(),
    'patientId': patientId,
    'doctorId': '00000000-0000-0000-0000-000000000303',
    'doctorNameEn': 'Dr. Mariam Adel',
    'doctorNameAr': 'د. مريم عادل',
    'exerciseKey': key,
    'sets': sets,
    'reps': reps,
    'createdAt': DateTime.now().toUtc().toIso8601String(),
  };

  Map<String, Object?> _session(Map<String, Object?> plan, Map<dynamic, dynamic> body, {int? formScore, int hoursAgo = 0}) => {
    'id': _id(),
    'patientId': plan['patientId'],
    'prescriptionId': plan['id'],
    'exerciseKey': plan['exerciseKey'],
    'engine': body['engine'],
    'completedAt': DateTime.now().toUtc().subtract(Duration(hours: hoursAgo)).toIso8601String(),
    'setsDone': body['setsDone'],
    'repsDone': body['repsDone'],
    'painLevel': body['painLevel'],
    'formScore': formScore,
    'measurementCount': (body['measurements'] as List?)?.length ?? 0,
    'confirmedAt': null,
    'doctorComment': null,
  };

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, Map<String, dynamic> query, Map<String, Object?> user) {
    if (!const {'me', 'physio', 'patients'}.contains(path.first)) return null;
    final isDoctor = user['role'] == 'doctor';
    final me = user['patientId'];
    for (final a in _booking.booked.where((a) => a['specialtyKey'] == 'physical_therapy')) {
      final id = '${a['patientId']}';
      if (_names.containsKey(id)) continue;
      _names[id] = ('${a['patientNameEn']}', '${a['patientNameAr']}');
      _plans.addAll([_plan(id, 'shoulder_raise', 2, 3), _plan(id, 'squat', 3, 10), _plan(id, 'neck_tilt', 2, 8)]);
    }
    if (!isDoctor) {
      user['canUsePhysicalTherapy'] = _booking.booked.any((a) => a['patientId'] == me && a['specialtyKey'] == 'physical_therapy');
    }
    if (path.first == 'me') return (200, user);
    if (user['canUsePhysicalTherapy'] != true) return _problem(403, isDoctor ? 'physio.not_therapist' : 'physio.no_booking');
    bool mine(Map<String, Object?> x) => isDoctor || x['patientId'] == me;
    switch ((method, path)) {
      case ('GET', ['patients']) when isDoctor:
        return (
          200,
          {
            'items': [
              for (final MapEntry(:key, :value) in _names.entries) {'id': key, 'nameEn': value.$1, 'nameAr': value.$2},
            ],
            'total': _names.length,
          },
        );
      case ('GET', ['physio', 'exercises']):
        return (
          200,
          [
            for (final (key, en, ar, joint, min, max, how) in _exercises)
              {
                'key': key,
                'nameEn': en,
                'nameAr': ar,
                'instructionsEn': how.$1,
                'instructionsAr': how.$2,
                'trackedJoint': joint,
                'minAngle': min,
                'maxAngle': max,
              },
          ],
        );
      case ('GET', ['physio', 'prescriptions']):
        return (200, [..._plans.where(mine)]);
      case ('POST', ['physio', 'prescriptions']) when isDoctor:
        _plans.removeWhere((p) => p['patientId'] == body['patientId'] && p['exerciseKey'] == body['exerciseKey']);
        final plan = _plan('${body['patientId']}', '${body['exerciseKey']}', body['sets'] as int, body['reps'] as int);
        _plans.insert(0, plan);
        return (200, plan);
      case ('GET', ['physio', 'sessions']):
        return (200, [..._sessions.where(mine)]);
      case ('POST', ['physio', 'sessions']):
        final plan = _plans.where((p) => mine(p) && p['id'] == body['prescriptionId']).firstOrNull;
        if (plan == null) return _problem(404, 'physio.prescription_not_found');
        final reps = body['measurements'] as List;
        final score = reps.isEmpty ? null : (100 * reps.where((m) => (m as Map)['isCorrect'] == true).length / reps.length).round();
        _sessions.insert(0, _session(plan, body, formScore: score));
        return (200, _sessions.first);
      case ('POST', ['physio', 'sessions', final id, 'confirm']) when isDoctor:
        final session = _sessions.firstWhere((s) => s['id'] == id);
        if (session['confirmedAt'] != null) return _problem(409, 'physio.confirmed');
        session.addAll({'confirmedAt': DateTime.now().toUtc().toIso8601String(), 'doctorComment': body['comment']});
        return (200, session);
      default:
        return null;
    }
  }
}
