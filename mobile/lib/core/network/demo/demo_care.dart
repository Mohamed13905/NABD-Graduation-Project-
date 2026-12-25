import 'package:dio/dio.dart';

import 'demo_articles.dart';
import 'demo_booking.dart';
import 'demo_messages.dart';
import 'demo_notifications.dart';
import 'demo_patients.dart';
import 'demo_physio.dart';
import 'demo_queue.dart';
import 'demo_records.dart';
import 'demo_stats.dart';

typedef DemoAnswer = (int status, Object? body);

/// The demo clinic's conversations and doctors. Its replies are fixed texts, not medical advice.
class DemoCare {
  DemoCare(this._live, {bool hasVisitToday = false}) {
    if (hasVisitToday) _booking.addVisitToday();
  }

  final DemoLive _live;
  late final _chat = DemoMessages(_live, _booking, _upload, (id) => _files[id]);
  late final _conversations = [..._seeds()];
  late final _booking = DemoBooking(_conversations, _notifications, _live);
  late final _notifications = DemoNotifications(_live);
  late final _queue = DemoQueue(_live, _booking);
  late final _records = DemoRecords(_notifications, _upload);
  late final _physio = DemoPhysio(_booking);
  late final _patients = DemoPatients(_booking, _physio);
  final _articles = DemoArticles();
  late final _stats = DemoStats(_booking);
  final _files = <String, Map<String, Object?>>{};
  final _contents = <String, MultipartFile>{};
  int _next = 5000;

  String _id() => '00000000-0000-0000-0001-${'${_next++}'.padLeft(12, '0')}';

  static String _now() => DateTime.now().toUtc().toIso8601String();

  static DemoAnswer _problem(int status, String code) => (status, {'status': status, 'code': code});

  DemoAnswer answer(String method, List<String> path, Map<dynamic, dynamic> body, RequestOptions request, Map<String, Object?>? user) {
    if ((method, path) case ('GET', ['doctors'])) return (200, demoDoctors(request.queryParameters['specialtyKey'] as String?));
    if (_articles.answer(method, path, body, user) case final answer?) return answer;
    if (_booking.open(method, path, request.queryParameters) case final answer?) return answer;
    if (user == null) return _problem(401, 'token.invalid');
    if (_stats.answer(method, path, request.queryParameters, user) case final answer?) return answer;
    if (_patients.answer(method, path, request.queryParameters, user) case final answer?) return answer;
    if (_physio.answer(method, path, body, request.queryParameters, user) case final answer?) return answer;
    if (_chat.answer(method, path, body, request, user) case final answer?) return answer;
    if (_notifications.answer(method, path, user) case final answer?) return answer;
    if (_queue.answer(method, path, body, user) case final answer?) return answer;
    if (_records.answer(method, path, body, request, user) case final answer?) return answer;
    if ((method, path) case ('GET', ['files', final id])) {
      final content = _contents[id];
      return content == null ? _problem(404, 'file.not_found') : (200, content.clone());
    }
    final mine = _conversations.where((c) => c['patientId'] == user['patientId']);
    Map<String, Object?>? own(String id) => mine.where((c) => c['id'] == id).firstOrNull;
    if (user['role'] == 'doctor') return _doctor(method, path, body, request, user);
    switch ((method, path)) {
      case ('GET', ['conversations']):
        return (200, [...mine.where((c) => _messages(c).isNotEmpty)].reversed.toList());
      case ('POST', ['conversations']):
        final c = _start(body, user);
        _conversations.add(c);
        return (200, c);
      case ('GET', ['conversations', final id]) when own(id) != null:
        return (200, own(id));
      case ('POST', ['conversations', final id, final action]) when own(id) != null:
        final c = own(id)!;
        if (c['status'] != 'in_progress') return _problem(409, 'conversation.ended');
        return switch (action) {
          'messages' => _send(c, body),
          'attachments' => (200, _upload(request.data as FormData)),
          'end' => (200, _end(c)),
          _ => _problem(404, 'not_found'),
        };
      case ('GET', ['conversations', ...]):
        return _problem(404, 'conversation.not_found');
      default:
        return _booking.answer(method, path, body, user) ?? _problem(503, 'demo.not_available');
    }
  }

  static List<Map<String, Object?>> _messages(Map<String, Object?> c) => c['messages']! as List<Map<String, Object?>>;

  Map<String, Object?> _start(Map<dynamic, dynamic> body, Map<String, Object?> user) {
    final (en, ar) = switch (body['specialtyKey']) {
      'ent' => ('ENT', 'الأنف والأذن والحنجرة'),
      'physical_therapy' => ('Physical Therapy', 'العلاج الطبيعي'),
      'dermatology' => ('Dermatology', 'الجلدية'),
      'orthopedics' => ('Orthopedics', 'العظام'),
      _ => ('Internal Medicine', 'الباطنة'),
    };
    return {
      'id': _id(),
      'patientId': user['patientId'],
      'patientNameEn': user['nameEn'],
      'patientNameAr': user['nameAr'],
      'specialtyKey': body['specialtyKey'],
      'specialtyNameEn': en,
      'specialtyNameAr': ar,
      'language': body['language'],
      'status': 'in_progress',
      'isEmergency': false,
      'hasAssessment': false,
      'lastActivityAt': _now(),
      'endedAt': null,
      'responseForPatient': null,
      'messages': <Map<String, Object?>>[],
    };
  }

  /// Ends the chat and writes its review, as the server and the AI do.
  Map<String, Object?> _end(Map<String, Object?> c) {
    final ar = c['language'] == 'ar';
    final said = [
      for (final m in _messages(c))
        if (m['role'] == 'patient' && m['text'] != null) '${m['text']}',
    ];
    return c
      ..['status'] = 'pending_doctor_review'
      ..['endedAt'] = _now()
      ..['review'] = {
        'urgency': 'routine',
        'summary': ar ? 'كتب المريض: ${said.join('، ')}' : 'The patient wrote: ${said.join(', ')}',
        'assessment': ar ? 'تقييم تجريبي يحتاج إلى مراجعة الطبيب.' : 'A demo assessment that needs a doctor.',
        'aiResponse': ar ? 'اشرب الماء واسترح، وراجع الطبيب إذا زادت الأعراض.' : 'Rest and drink water. See a doctor if it gets worse.',
        'symptoms': said.take(1).toList(),
        'medicalHistory': <String>[],
        'answers': said.skip(1).toList(),
        'measurements': <String>[],
        'recommendations': [ar ? 'متابعة الأعراض يوميًا' : 'Follow the symptoms daily'],
        'warningSigns': <String>[],
        'editedResponse': null,
        'decision': null,
        'appointmentId': null,
        'acknowledgedAt': null,
      };
  }

  static Map<String, Object?> _reviewOf(Map<String, Object?> c) => c['review']! as Map<String, Object?>;

  /// The version is the number of changes so far.
  static Map<String, Object?> _reviewJson(Map<String, Object?> c, {bool withMessages = true}) => {
    for (final key in [
      'patientId',
      'patientNameEn',
      'patientNameAr',
      'specialtyKey',
      'specialtyNameEn',
      'specialtyNameAr',
      'status',
      'isEmergency',
      'endedAt',
    ])
      key: c[key],
    ..._reviewOf(c),
    'conversationId': c['id'],
    'hasAiSummary': _reviewOf(c)['summary'] != null,
    'rowVersion': 'v${c['version'] ?? 0}',
    'messages': withMessages ? _messages(c) : const <Object>[],
    'sources': const [
      {'fileName': 'demo-guide.pdf', 'excerpt': 'A demo passage.'},
    ],
  };

  DemoAnswer _doctor(String method, List<String> path, Map<dynamic, dynamic> body, RequestOptions request, Map<String, Object?> user) {
    final keys = user['specialtyKeys']! as List<Object?>;
    final mine = _conversations.where((c) => c['review'] != null && keys.contains(c['specialtyKey']));
    Map<String, Object?>? own(String id) => mine.where((c) => c['id'] == id).firstOrNull;
    switch ((method, path)) {
      case ('GET', ['reviews']):
        final status = request.queryParameters['status'];
        int rank(Map<String, Object?> c) =>
            c['status'] != 'pending_doctor_review' ? 9 : const {'emergency': 0, 'urgent': 1}[_reviewOf(c)['urgency']] ?? 2;
        final found = [...mine.where((c) => status == null || c['status'] == status)]..sort((a, b) => rank(a) - rank(b));
        return (200, [for (final c in found) _reviewJson(c, withMessages: false)]);
      case ('GET', ['reviews', final id]) when own(id) != null:
        return (200, _reviewJson(own(id)!));
      case ('POST', ['emergencies', final id, 'acknowledge']) when own(id) != null:
        _reviewOf(own(id)!)['acknowledgedAt'] = _now();
        return (200, null);
      case ('POST', ['reviews', final id, final action]) when own(id) != null:
        return _decide(own(id)!, action, body, user);
      case (_, ['reviews', ...]):
        return _problem(404, 'review.not_found');
      default:
        return _problem(503, 'demo.not_available');
    }
  }

  DemoAnswer _decide(Map<String, Object?> c, String action, Map<dynamic, dynamic> body, Map<String, Object?> user) {
    final review = _reviewOf(c);
    if (body['rowVersion'] != 'v${c['version'] ?? 0}') return _problem(409, 'review.stale');
    if (c['status'] != 'pending_doctor_review') return _problem(409, 'review.not_pending');
    final (status, decision) = switch (action) {
      'confirm' => ('confirmed', 'confirm_ai_response'),
      'edit' => ('edited', 'edit_ai_response'),
      _ => ('appointment_required', 'request_patient_appointment'),
    };
    if (action == 'confirm' && review['aiResponse'] == null) return _problem(409, 'review.no_ai_response');
    review['editedResponse'] = body['response'];
    review['decision'] = {'action': decision, 'doctorId': user['doctorId'], 'at': _now(), 'reason': body['reason']};
    c['status'] = status;
    c['version'] = (c['version'] as int? ?? 0) + 1;
    c['responseForPatient'] = action == 'confirm' ? review['aiResponse'] : body['response'];
    final (kind, en, ar) = switch (action) {
      'confirm' => (
        'conversation_reviewed',
        'Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.',
        'راجع الطبيب محادثتك، وأكّد المعلومات والإرشادات التي قدّمها نبض AI.',
      ),
      'edit' => (
        'conversation_reviewed',
        "Your conversation has been reviewed by the doctor. Please find the doctor's updated response below.",
        'راجع الطبيب محادثتك. ستجد رد الطبيب المُحدَّث بالأسفل.',
      ),
      _ => (
        'appointment_requested',
        'After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. '
            'Please proceed to the appointment booking section to select a suitable date and time.',
        'بعد مراجعة محادثتك، يوصي الطبيب بحجز موعد لتقييم حالتك. انتقل إلى قسم حجز المواعيد لاختيار التاريخ والوقت المناسبين.',
      ),
    };
    _notifications.add('${c['patientId']}', kind, en, ar, conversationId: c['id']);
    return (200, _reviewJson(c));
  }

  /// Finished chats of other patients, one per status a doctor can meet.
  Iterable<Map<String, Object?>> _seeds() sync* {
    for (final specialty in ['internal_medicine', 'ent', 'physical_therapy']) {
      for (final (n, en, ar, text, status) in [
        (1, 'Hany Samir', 'هاني سمير', 'أشعر بدوخة وضغطي 190/120', 'pending_doctor_review'),
        (2, 'Laila Omar', 'ليلى عمر', 'صداع منذ يومين', 'pending_doctor_review'),
        (3, 'Karim Fathy', 'كريم فتحي', 'سؤال عن نتيجة التحليل', 'confirmed'),
        (4, 'Nada Hassan', 'ندى حسن', 'ألم خفيف بعد المشي', 'appointment_required'),
        (5, 'Omar Zaki', 'عمر زكي', 'تعب متكرر', 'appointment_confirmed'),
      ]) {
        final c = _start({'specialtyKey': specialty, 'language': 'ar'}, {'patientId': 'seed-$n', 'nameEn': en, 'nameAr': ar});
        _add(c, 'patient', 'text', text);
        _add(c, 'assistant', 'question', 'منذ متى بدأت الأعراض؟');
        _add(c, 'patient', 'text', 'منذ يومين');
        _add(c, 'assistant', 'assessment', 'تقييم تجريبي يحتاج إلى مراجعة الطبيب.');
        _end(c)['status'] = status;
        final review = _reviewOf(c);
        if (n == 1) {
          review.addAll({
            'urgency': 'urgent',
            'measurements': ['ضغط الدم 190/120'],
            'warningSigns': ['ضغط دم مرتفع جدًا'],
          });
        }
        if (status != 'pending_doctor_review') {
          review['decision'] = {
            'action': n == 3 ? 'confirm_ai_response' : 'request_patient_appointment',
            'doctorId': 'other',
            'at': _now(),
            'reason': n == 3 ? null : 'فحص سريري',
          };
        }
        yield c;
      }
    }
  }

  Map<String, Object?> _upload(FormData form) {
    final file = form.files.single.value;
    final id = _id();
    _contents[id] = file;
    return _files[id] = {'id': id, 'fileName': file.filename, 'contentType': '${file.contentType}', 'sizeBytes': file.length};
  }

  void _add(Map<String, Object?> c, String role, String kind, String? text, {Object? clientId, Object? file}) {
    _messages(c)
        .add({'id': _id(), 'clientMessageId': clientId, 'role': role, 'kind': kind, 'text': text, 'attachment': file, 'sentAt': _now()});
    c['lastActivityAt'] = _now();
  }

  DemoAnswer _send(Map<String, Object?> c, Map<dynamic, dynamic> body) {
    final text = body['text'] as String?;
    final ar = c['language'] == 'ar';
    _add(c, 'patient', 'text', text, clientId: body['clientMessageId'], file: _files[body['attachmentId']]);
    if (RegExp('chest pain|الم (بال|في ال)صدر', caseSensitive: false).hasMatch((text ?? '').replaceAll('أ', 'ا'))) {
      _add(c, 'system', 'emergency_guidance', ar ? 'اتصل بـ 123 الآن.' : 'Call 123 now.');
      _end(c)['isEmergency'] = true;
      _reviewOf(c).addAll({
        'urgency': 'emergency',
        'warningSigns': [ar ? 'ألم في الصدر' : 'Chest pain'],
      });
      for (final doctor in demoDoctors('${c['specialtyKey']}')) {
        _notifications.add(
          '${doctor['id']}',
          'emergency_alert',
          'Possible emergency in NABD AI Chat. Open the emergency list now.',
          'حالة طارئة محتملة في محادثة نبض AI. افتح قائمة الطوارئ الآن.',
          conversationId: c['id'],
        );
      }
    } else if (RegExp('tooth|teeth|أسنان|سن', caseSensitive: false).hasMatch(text ?? '')) {
      _add(c, 'assistant', 'out_of_scope', ar ? 'هذا السؤال يخص تخصصًا آخر.' : 'This belongs to another specialty.');
    } else {
      final written = _messages(c).where((m) => m['role'] == 'patient').length;
      final questions = ar
          ? ['منذ متى بدأت الأعراض؟', 'هل لديك أمراض مزمنة أو حساسية من أدوية؟']
          : ['When did the symptoms start?', 'Do you have any chronic illness or drug allergy?'];
      // As on the server, the assessment itself is hidden and only announced.
      if (written <= questions.length) {
        _add(c, 'assistant', 'question', questions[written - 1]);
      } else {
        c['hasAssessment'] = true;
      }
    }
    return (200, {'aiAvailable': true, 'conversation': c});
  }

  static List<Map<String, Object?>> demoDoctors([String? specialtyKey]) => [
    for (final (n, en, ar, key) in [
      (302, 'Dr. Sara Nabil', 'د. سارة نبيل', 'internal_medicine'),
      (304, 'Dr. Youssef Fahmy', 'د. يوسف فهمي', 'ent'),
      (303, 'Dr. Mariam Adel', 'د. مريم عادل', 'physical_therapy'),
      (305, 'Dr. Salma Hany', 'د. سلمى هاني', 'dermatology'),
      (306, 'Dr. Tarek Saad', 'د. طارق سعد', 'orthopedics'),
    ])
      if (specialtyKey == null || specialtyKey == key)
        {
          'id': '00000000-0000-0000-0000-${'$n'.padLeft(12, '0')}',
          'nameEn': en,
          'nameAr': ar,
          'titleEn': 'Consultant',
          'titleAr': 'استشاري',
          'bioEn': '',
          'bioAr': '',
          'years': 10,
          'fee': 400,
          'currency': 'EGP',
          'isActive': true,
          'specialtyKeys': [key],
          'schedules': [
            for (final day in ['sunday', 'monday', 'tuesday', 'wednesday', 'thursday'])
              {
                'id': '$n$day',
                'branchId': day == 'thursday' ? 'b2' : 'b1',
                'day': day,
                'startTime': '10:00',
                'endTime': '18:00',
                'slotMinutes': 30,
              },
          ],
        },
  ];
}
