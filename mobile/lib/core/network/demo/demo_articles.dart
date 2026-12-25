import 'demo_care.dart';

/// Articles anyone may read and doctors may write. An image stays inside its article.
class DemoArticles {
  final _all = _seeds();
  int _next = 9000;

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, Map<String, Object?>? user) {
    if (path.first != 'articles') return null;
    if (method == 'GET') return (200, [..._all]);
    if (user == null) return (401, {'status': 401, 'code': 'token.invalid'});
    if (user['role'] != 'doctor') return (403, {'status': 403, 'code': 'forbidden'});
    // As on the server, a text in one language is used for both.
    String text(String key, String other) => '${body[key]}'.trim().isEmpty ? '${body[other]}' : '${body[key]}';
    Map<String, Object?> content() => {
      'specialtyKey': body['specialtyKey'],
      'titleEn': text('titleEn', 'titleAr'),
      'titleAr': text('titleAr', 'titleEn'),
      'bodyEn': text('bodyEn', 'bodyAr'),
      'bodyAr': text('bodyAr', 'bodyEn'),
      'coverUrl': ?body['cover'],
    };
    if (method == 'POST') {
      final article = {
        'id': 'article${_next++}',
        'authorDoctorId': user['doctorId'],
        'authorNameEn': user['nameEn'],
        'authorNameAr': user['nameAr'],
        'publishedAt': DateTime.now().toUtc().toIso8601String(),
        'coverUrl': null,
        ...content(),
      };
      _all.insert(0, article);
      return (200, article);
    }
    final own = _all.where((a) => a['id'] == path.last && a['authorDoctorId'] == user['doctorId']).firstOrNull;
    if (own == null) return (404, {'status': 404, 'code': 'article.not_found'});
    if (method == 'DELETE') {
      _all.remove(own);
      return (204, null);
    }
    return (200, own..addAll(content()));
  }
}

/// Newest first. General advice only.
List<Map<String, Object?>> _seeds() => [
  for (final (n, key, doctor, en, ar, titleEn, titleAr, bodyEn, bodyAr) in [
    (
      1,
      'internal_medicine',
      302,
      'Dr. Sara Nabil',
      'د. سارة نبيل',
      'Getting ready for your doctor’s visit',
      'كيف تستعد لزيارة الطبيب',
      'Write down your symptoms, when they started and what makes them better or worse.\n\n'
          'Bring a list of your medicines and your latest test results.\n\n'
          'Ask about anything you did not understand before you leave.',
      'اكتب الأعراض ومتى بدأت وما الذي يخففها أو يزيدها.\n\n'
          'أحضر قائمة بأدويتك وآخر نتائج التحاليل.\n\n'
          'اسأل عن أي شيء لم تفهمه قبل أن تغادر.',
    ),
    (
      2,
      'physical_therapy',
      303,
      'Dr. Mariam Adel',
      'د. مريم عادل',
      'Short breaks when you sit all day',
      'فترات راحة قصيرة لمن يجلس طوال اليوم',
      'Stand up and walk for a few minutes every hour.\n\nKeep your screen at eye level and your feet flat on the floor.',
      'قف وتحرك بضع دقائق كل ساعة.\n\nاجعل الشاشة في مستوى العين وقدميك على الأرض.',
    ),
    (
      3,
      null,
      302,
      'Dr. Sara Nabil',
      'د. سارة نبيل',
      'Simple habits for better sleep',
      'عادات بسيطة لنوم أفضل',
      'Go to bed and wake up at the same time each day.\n\nKeep your room dark and quiet, and put your phone away before bed.',
      'نم واستيقظ في الموعد نفسه كل يوم.\n\nاجعل غرفتك مظلمة وهادئة، وأبعد الهاتف قبل النوم.',
    ),
  ])
    {
      'id': 'article$n',
      'specialtyKey': key,
      'authorDoctorId': '00000000-0000-0000-0000-${'$doctor'.padLeft(12, '0')}',
      'authorNameEn': en,
      'authorNameAr': ar,
      'titleEn': titleEn,
      'titleAr': titleAr,
      'bodyEn': bodyEn,
      'bodyAr': bodyAr,
      'publishedAt': DateTime.now().toUtc().subtract(Duration(days: n * 6)).toIso8601String(),
      'coverUrl': null,
    },
];
