import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../live/live_service.dart';
import 'demo_care.dart';
import 'demo_messages.dart';

/// Answers requests with demo data when no API_BASE_URL is set. It replaces only the network, so interceptors,
/// parsing and errors work as with the real server. Each phase adds the endpoints it needs.
class DemoBackend implements HttpClientAdapter {
  /// With [hasVisitToday], the demo patient has a confirmed visit soon, to try check-in and the live queue.
  DemoBackend({this.hasVisitToday = false});

  final bool hasVisitToday;
  static const code = '123456';
  static const password = 'nabd1234';

  /// Accounts by email. New sign-ups are forgotten when the app closes.
  final _accounts = {
    for (final (n, email, en, ar, role, keys, physio) in [
      (1, 'patient@nabd.test', 'Sara Atef', 'ساره عاطف', 'patient', <String>[], false),
      (2, 'sara@nabd.test', 'Dr. Sara Nabil', 'د. سارة نبيل', 'doctor', ['internal_medicine'], false),
      (3, 'mariam@nabd.test', 'Dr. Mariam Adel', 'د. مريم عادل', 'doctor', ['physical_therapy'], true),
      (4, 'admin@nabd.test', 'Clinic Admin', 'مدير العيادة', 'admin', <String>[], false),
    ])
      email: _Account(password, {
        'id': _id(100 + n),
        'nameEn': en,
        'nameAr': ar,
        'email': email,
        'role': role,
        'patientId': role == 'patient' ? _id(200 + n) : null,
        'doctorId': role == 'doctor' ? _id(300 + n) : null,
        'specialtyKeys': keys,
        'canUsePhysicalTherapy': physio,
      }),
  };

  /// Tests cut the connection with this.
  bool isOffline = false;

  final _live = DemoLive();
  late final _care = DemoCare(_live, hasVisitToday: hasVisitToday);

  /// Stands in for the server's SignalR hubs.
  LiveConnection connect(LiveHub hub) => DemoConnection(_live, hub);

  /// Sign-ups waiting for their code, and password resets, by challenge id.
  final _challenges = <String, _Account>{};
  int _next = 1000;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (isOffline) throw DioException.connectionError(requestOptions: options, reason: 'offline');
    final body = options.data is Map ? options.data as Map : const <String, Object?>{};
    final clinic = _clinics[options.headers['X-NABD-Clinic'] ?? 'nabd'];
    if (clinic == null) return _problem(404, 'clinic.not_found');
    return switch ('${options.method} ${options.path}') {
      'GET /clinic' => _json(200, clinic),
      'GET /specialties' => _json(200, _specialties),
      'POST /auth/login' => _login('${body['email']}', '${body['password']}'),
      'POST /auth/register' => _register(body),
      'POST /auth/forgot-password' => _challenge(_accounts[_key('${body['email']}')]),
      'POST /auth/resend-otp' => _json(204, null),
      'POST /auth/verify-otp' => _verify(body, (account) {
        _accounts[account.email] = account;
        return _session(account);
      }),
      'POST /auth/reset-password' => _verify(body, (account) {
        account.password = '${body['newPassword']}';
        return _json(204, null);
      }),
      'POST /auth/refresh' => _refresh('${options.headers['Cookie']}'),
      'POST /auth/logout' => _json(204, null),
      _ => _signedIn(options, body),
    };
  }

  @override
  void close({bool force = false}) {}

  ResponseBody _signedIn(RequestOptions options, Map<dynamic, dynamic> body) {
    final account = _accounts['${options.headers['Authorization']}'.replaceFirst('Bearer demo-', '')];
    final path = options.path.split('/').skip(1).toList();
    final (status, answer) = _care.answer(options.method, path, body, options, account?.user);
    // A file, as it was uploaded.
    if (answer is MultipartFile) return ResponseBody(answer.finalize(), status);
    return _json(status, answer);
  }

  ResponseBody _login(String email, String password) {
    final account = _accounts[_key(email)];
    return account == null || account.password != password ? _problem(401, 'auth.invalid') : _session(account);
  }

  ResponseBody _register(Map<dynamic, dynamic> body) {
    final email = _key('${body['email']}');
    final account = _Account('${body['password']}', {
      'id': _id(_next++),
      'nameEn': body['nameEn'],
      'nameAr': body['nameAr'],
      'email': email,
      'role': 'patient',
      'patientId': _id(_next++),
      'doctorId': null,
      'specialtyKeys': <String>[],
      'canUsePhysicalTherapy': false,
    });
    // As on the server, an address that has an account gets the same answer but no working code.
    return _challenge(_accounts.containsKey(email) ? null : account);
  }

  ResponseBody _challenge(_Account? account) {
    final id = _id(_next++);
    if (account != null) _challenges[id] = account;
    return _json(200, {'challengeId': id});
  }

  ResponseBody _verify(Map<dynamic, dynamic> body, ResponseBody Function(_Account) then) {
    final account = _challenges[body['challengeId']];
    if (account == null || body['code'] != code) return _problem(400, 'otp.invalid');
    _challenges.remove(body['challengeId']);
    return then(account);
  }

  ResponseBody _refresh(String cookie) {
    final account = _accounts[cookie.replaceFirst('nabd_refresh=demo-', '')];
    return account == null ? _problem(401, 'token.invalid') : _session(account);
  }

  static ResponseBody _session(_Account account) => _json(
    200,
    {
      'accessToken': 'demo-${account.email}',
      'expiresAt': DateTime.now().toUtc().add(const Duration(minutes: 15)).toIso8601String(),
      'user': account.user,
    },
    {
      'set-cookie': ['nabd_refresh=demo-${account.email}; path=/api/auth; secure; httponly'],
    },
  );

  static String _key(String email) => email.trim().toLowerCase();

  static String _id(int n) => '00000000-0000-0000-0000-${'$n'.padLeft(12, '0')}';

  static ResponseBody _problem(int status, String code) => _json(status, {'status': status, 'code': code});

  static ResponseBody _json(int status, Object? body, [Map<String, List<String>> headers = const {}]) => ResponseBody.fromString(
    body == null ? '' : jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
      ...headers,
    },
  );

  static final _clinics = {
    'nabd': _clinic('nabd', 'NABD Clinic', 'عيادة نبض', '#0B8FAC', '#7BC1B7'),
    'giza': _clinic('giza', 'Giza Care Center', 'مركز الجيزة للرعاية', '#6D4AA8', '#C3A6E8'),
  };

  static Map<String, Object?> _clinic(String slug, String en, String ar, String primary, String secondary) => {
    'slug': slug,
    'nameEn': en,
    'nameAr': ar,
    'contactEmail': 'info@nabd.test',
    'contactPhone': '+201000000000',
    'timeZoneId': 'Africa/Cairo',
    'logoUrl': null,
    'primaryColor': primary,
    'secondaryColor': secondary,
    'theme': 'light',
    'language': 'ar',
  };

  static final _specialties = [
    _specialty(1, 'internal_medicine', 'Internal Medicine', 'الباطنة', 'Stethoscope'),
    _specialty(2, 'ent', 'ENT', 'الأنف والأذن والحنجرة', 'Ear'),
    _specialty(3, 'physical_therapy', 'Physical Therapy', 'العلاج الطبيعي', 'Activity', module: 'physical_therapy'),
    _specialty(4, 'dermatology', 'Dermatology', 'الجلدية', 'Sparkles'),
    _specialty(5, 'orthopedics', 'Orthopedics', 'العظام', 'Bone'),
  ];

  static Map<String, Object> _specialty(int n, String key, String en, String ar, String icon, {String module = 'none'}) => {
    'id': _id(n),
    'key': key,
    'nameEn': en,
    'nameAr': ar,
    'descriptionEn': 'Consultations and follow-up',
    'descriptionAr': 'استشارات ومتابعة',
    'icon': icon,
    'module': module,
    'isActive': true,
    'isBookable': true,
    'aiEnabled': true,
  };
}

class _Account {
  _Account(this.password, this.user);

  String password;
  final Map<String, Object?> user;

  String get email => user['email']! as String;
}
