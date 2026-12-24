import 'dart:async';

import 'package:dio/dio.dart';

import '../../contracts/json.dart';
import '../../live/live_service.dart';
import 'demo_booking.dart';
import 'demo_care.dart';

/// Carries the demo server's live events.
class DemoLive {
  final _events = StreamController<(LiveHub, String, Json)>.broadcast();

  void send(LiveHub hub, String name, Json data) => _events.add((hub, name, data));
}

class DemoConnection implements LiveConnection {
  DemoConnection(this._live, this._hub);

  final DemoLive _live;
  final LiveHub _hub;
  StreamSubscription<void>? _subscription;

  @override
  Future<void> start({required void Function(String name, Json data) onEvent, required void Function() onClosed}) async {
    _subscription = _live._events.stream.where((e) => e.$1 == _hub).listen((e) => onEvent(e.$2, e.$3));
  }

  @override
  Future<void> stop() async => _subscription?.cancel();
}

/// Demo messages. The other person receives, reads and answers by themselves, a few seconds later.
class DemoMessages {
  DemoMessages(this._live, this._booking, this._upload, this._file);

  final DemoLive _live;
  final DemoBooking _booking;
  final Map<String, Object?> Function(FormData form) _upload;
  final Map<String, Object?>? Function(Object? id) _file;
  int _next = 9000;

  static const _sara = '00000000-0000-0000-0000-000000000302';
  static const _mariam = '00000000-0000-0000-0000-000000000303';

  /// The names of patients who have written.
  final _patients = {
    '00000000-0000-0000-0000-000000000201': ('Sara Atef', 'ساره عاطف'),
    'seed-2': ('Laila Omar', 'ليلى عمر'),
    'seed-3': ('Karim Fathy', 'كريم فتحي'),
  };

  late final _messages = [
    _message('00000000-0000-0000-0000-000000000201', _sara, false, 'هل أتناول الدواء قبل الأكل أم بعده؟', hoursAgo: 27, isRead: true),
    _message('00000000-0000-0000-0000-000000000201', _sara, true, 'بعد الأكل. How do you feel today?', hoursAgo: 1),
    _message('seed-2', _sara, false, 'Thank you, doctor. The headache is gone.', hoursAgo: 2),
    _message('seed-3', _mariam, false, 'My knee hurts when I climb stairs.', hoursAgo: 3),
  ];

  Map<String, Object?> _message(
    String patientId,
    String doctorId,
    bool isFromDoctor,
    String text, {
    int hoursAgo = 0,
    bool isRead = false,
    Object? file,
  }) {
    final at = DateTime.now().toUtc().subtract(Duration(hours: hoursAgo)).toIso8601String();
    return {
      'id': '00000000-0000-0000-0003-${'${_next++}'.padLeft(12, '0')}',
      'patientId': patientId,
      'doctorId': doctorId,
      'isFromDoctor': isFromDoctor,
      'text': text,
      'attachment': file,
      'sentAt': at,
      'deliveredAt': isRead ? at : null,
      'readAt': isRead ? at : null,
      'status': isRead ? 'read' : 'sent',
    };
  }

  DemoAnswer? answer(String method, List<String> path, Map<dynamic, dynamic> body, RequestOptions request, Map<String, Object?> user) {
    if (path.first != 'messages' && path.first != 'chat') return null;
    final isDoctor = user['role'] == 'doctor';
    final me = user[isDoctor ? 'doctorId' : 'patientId'];
    final (mine, other) = isDoctor ? ('doctorId', 'patientId') : ('patientId', 'doctorId');
    final own = _messages.where((m) => m[mine] == me);
    final received = own.where((m) => m['isFromDoctor'] != isDoctor);
    switch ((method, path)) {
      case ('GET', ['messages', 'threads']):
        for (final a in _booking.booked) {
          _patients['${a['patientId']}'] = ('${a['patientNameEn']}', '${a['patientNameAr']}');
        }
        final others = {
          ...own.toList().reversed.map((m) => m[other]! as String),
          ..._booking.booked.where((a) => a[mine] == me).map((a) => a[other]! as String),
        };
        final threads = [for (final id in others) _thread('$me', id, isDoctor, own.where((m) => m[other] == id).toList())];
        return (200, threads..sort((a, b) => '${b['lastMessageAt'] ?? ''}'.compareTo('${a['lastMessageAt'] ?? ''}')));
      case ('GET', ['messages']):
        return (200, [...own.where((m) => m[other] == request.queryParameters[other])]);
      case ('POST', ['messages', 'attachments']):
        return (200, _upload(request.data as FormData));
      case ('POST', ['messages']):
        final to = body[other]! as String;
        final (patientId, doctorId) = isDoctor ? (to, '$me') : ('$me', to);
        final message = _message(patientId, doctorId, isDoctor, body['text'] as String? ?? '', file: _file(body['attachmentId']));
        _add(message);
        _answerLater(message);
        return (200, message);
      case ('POST', ['chat', 'messages', 'delivered']):
        final ids = body['messageIds'] as List?;
        _move(received.where((m) => m['status'] == 'sent' && (ids?.contains(m['id']) ?? true)).toList(), 'delivered');
        return (204, null);
      case ('POST', ['chat', 'messages', 'read']):
        final last = received.firstWhere((m) => m['id'] == body['lastReadMessageId']);
        final upTo = received.where((m) => m[other] == last[other] && '${m['sentAt']}'.compareTo('${last['sentAt']}') <= 0);
        _move(upTo.where((m) => m['status'] != 'read').toList(), 'read');
        return (204, null);
      default:
        return null;
    }
  }

  Map<String, Object?> _thread(String me, String other, bool isDoctor, List<Map<String, Object?>> messages) {
    final (patientId, doctorId) = isDoctor ? (other, me) : (me, other);
    final doctor = DemoCare.demoDoctors().firstWhere((d) => d['id'] == doctorId);
    final (en, ar) = _patients[patientId] ?? ('Patient', 'مريض');
    return {
      'patientId': patientId,
      'doctorId': doctorId,
      'patientNameEn': en,
      'patientNameAr': ar,
      'doctorNameEn': doctor['nameEn'],
      'doctorNameAr': doctor['nameAr'],
      'lastMessageAt': messages.lastOrNull?['sentAt'],
      'unread': messages.where((m) => m['isFromDoctor'] != isDoctor && m['status'] != 'read').length,
      'lastMessage': messages.lastOrNull,
    };
  }

  void _add(Map<String, Object?> m) {
    _messages.add(m);
    _live.send(LiveHub.chat, 'MessageCreated', {
      'patientId': m['patientId'],
      'doctorId': m['doctorId'],
      'messageId': m['id'],
      'isFromDoctor': m['isFromDoctor'],
    });
  }

  void _move(List<Map<String, Object?>> messages, String status) {
    if (messages.isEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    final isRead = status == 'read';
    for (final m in messages) {
      m.addAll({'status': status, 'deliveredAt': m['deliveredAt'] ?? now, 'readAt': isRead ? now : null});
    }
    _live.send(LiveHub.chat, isRead ? 'MessagesRead' : 'MessageDelivered', {
      'patientId': messages.first['patientId'],
      'doctorId': messages.first['doctorId'],
      'messageIds': [for (final m in messages) m['id']],
      isRead ? 'readAt' : 'deliveredAt': now,
    });
  }

  void _answerLater(Map<String, Object?> m) {
    Timer(const Duration(seconds: 1), () => _move([m], 'delivered'));
    Timer(const Duration(seconds: 2), () => _move([m], 'read'));
    Timer(const Duration(seconds: 4), () {
      const text = 'رد تجريبي تلقائي. This is an automatic demo reply.';
      _add(_message('${m['patientId']}', '${m['doctorId']}', m['isFromDoctor'] == false, text));
    });
  }
}
