import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import 'demo_care.dart';
import 'demo_notifications.dart';

/// Demo prescriptions and files. A shared file gets a doctor's comment by itself, a few seconds later.
class DemoRecords {
  DemoRecords(this._notifications, this._upload);

  static const _patient = '00000000-0000-0000-0000-000000000201';

  final DemoNotifications _notifications;
  final Map<String, Object?> Function(FormData form) _upload;

  static String _daysAgo(int days) => DateTime.now().toUtc().subtract(Duration(days: days)).toIso8601String();

  late final _prescriptions = <Map<String, Object?>>[
    {
      'id': 'rx1',
      'patientId': _patient,
      'doctorId': '00000000-0000-0000-0000-000000000302',
      'doctorNameEn': 'Dr. Sara Nabil',
      'doctorNameAr': 'د. سارة نبيل',
      'specialtyKey': 'internal_medicine',
      'issuedAt': _daysAgo(20),
      'diagnosis': 'Demo diagnosis: vitamin D deficiency',
      'notes': 'Repeat the test after two months.',
      'medications': [
        {
          'name': 'Demo vitamin D',
          'dosage': '1 capsule',
          'frequency': 'Once a week',
          'duration': '8 weeks',
          'instructions': 'After a meal',
        },
        {'name': 'Demo calcium', 'dosage': '1 tablet', 'frequency': 'Once a day', 'duration': null, 'instructions': null},
      ],
      'tests': [
        {'name': 'Vitamin D level', 'kind': 'lab'},
      ],
    },
  ];

  late final _documents = [
    _document(
      _upload(
        FormData.fromMap({
          'file': MultipartFile.fromBytes(
            utf8.encode(_pdf),
            filename: 'demo-lab-result.pdf',
            contentType: DioMediaType('application', 'pdf'),
          ),
        }),
      ),
      _patient,
      kind: 'lab',
      specialtyKey: 'internal_medicine',
      at: _daysAgo(21),
    )..['doctorComment'] = 'تعليق تجريبي: النتيجة منخفضة قليلًا. A demo comment.',
    // One that waits for the doctor.
    _document(
      _upload(
        FormData.fromMap({
          'file': MultipartFile.fromBytes(
            utf8.encode(_pdf),
            filename: 'demo-blood-test.pdf',
            contentType: DioMediaType('application', 'pdf'),
          ),
        }),
      ),
      'seed-1',
      kind: 'lab',
      specialtyKey: 'internal_medicine',
      note: 'نتيجة تجريبية. Is this result normal?',
      at: _daysAgo(1),
    ),
  ];

  static Map<String, Object?> _document(
    Map<String, Object?> file,
    Object? patientId, {
    required String kind,
    required String at,
    String? specialtyKey,
    String? note,
  }) => {
    ...file,
    'patientId': patientId,
    'kind': kind,
    'specialtyKey': specialtyKey,
    'patientNote': note,
    'doctorComment': null,
    'reviewedAt': null,
    'createdAt': at,
  };

  DemoAnswer? _doctor(String method, List<String> path, Map<dynamic, dynamic> body, Object? patientId, Map<String, Object?> doctor) {
    final keys = doctor['specialtyKeys']! as List<Object?>;
    bool isSeen(Map<String, Object?> r) => r['patientId'] == patientId && keys.contains(r['specialtyKey']);
    switch ((method, path)) {
      case ('GET', ['prescriptions']):
        return (200, [..._prescriptions.where(isSeen)]);
      case ('GET', ['documents']):
        return (200, [..._documents.reversed.where(isSeen)]);
      case ('POST', ['prescriptions']):
        _prescriptions.insert(0, {
          'id': 'rx${_prescriptions.length + 1}',
          'patientId': '${body['patientId']}',
          'doctorId': '${doctor['doctorId']}',
          'doctorNameEn': '${doctor['nameEn']}',
          'doctorNameAr': '${doctor['nameAr']}',
          'specialtyKey': '${body['specialtyKey']}',
          'issuedAt': _daysAgo(0),
          'diagnosis': '${body['diagnosis']}',
          'notes': body['notes'],
          'medications': body['medications'],
          'tests': body['tests'],
        });
        _notifications.add(
          '${body['patientId']}',
          'record_updated',
          'Your doctor sent you a prescription. You can find it in your medical history.',
          'أرسل لك طبيبك روشتة. تجدها في سجلك الطبي.',
        );
        return (200, _prescriptions.first);
      case ('POST', ['documents', final id, 'review']):
        final document = _documents.where((d) => d['id'] == id && keys.contains(d['specialtyKey'])).firstOrNull;
        if (document == null) return (404, {'status': 404, 'code': 'document.not_found'});
        _comment(document, '${body['comment']}');
        return (200, document);
      default:
        return null;
    }
  }

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, RequestOptions request, Map<String, Object?> user) {
    if (user['role'] == 'doctor') return _doctor(method, path, body, request.queryParameters['patientId'], user);
    final me = user['patientId'];
    if (me == null) return null;
    bool isMine(Map<String, Object?> r) => r['patientId'] == me;
    switch ((method, path)) {
      case ('GET', ['prescriptions']):
        return (200, [..._prescriptions.where(isMine)]);
      case ('GET', ['documents']):
        return (200, [..._documents.reversed.where(isMine)]);
      case ('POST', ['documents']):
        final form = request.data as FormData;
        final fields = Map.fromEntries(form.fields);
        final document = _document(
          _upload(form),
          me,
          kind: fields['kind']!,
          specialtyKey: fields['specialtyKey'],
          note: fields['note'],
          at: _daysAgo(0),
        );
        _documents.add(document);
        if (document['specialtyKey'] != null) {
          Timer(const Duration(seconds: 4), () {
            // Not when the doctor was faster.
            if (document['doctorComment'] == null) _comment(document, 'تعليق تجريبي تلقائي. This is an automatic demo comment.');
          });
        }
        return (200, document);
      default:
        return null;
    }
  }

  void _comment(Map<String, Object?> document, String text) {
    document.addAll({'doctorComment': text, 'reviewedAt': _daysAgo(0)});
    _notifications.add(
      '${document['patientId']}',
      'record_updated',
      'A doctor commented on a file you uploaded. You can read it in your medical history.',
      'علّق طبيب على ملف رفعته. يمكنك قراءة التعليق في سجلك الطبي.',
    );
  }

  static const _pdf = '''
%PDF-1.4
1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj
2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj
3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 400 200]/Contents 4 0 R/Resources<</Font<</F 5 0 R>>>>>>endobj
4 0 obj<</Length 53>>stream
BT /F 20 Tf 40 100 Td (Demo lab result, not real) Tj ET
endstream endobj
5 0 obj<</Type/Font/Subtype/Type1/BaseFont/Helvetica>>endobj
trailer<</Root 1 0 R>>
%%EOF''';
}
