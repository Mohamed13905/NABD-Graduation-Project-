import '../../live/live_service.dart';
import 'demo_care.dart';
import 'demo_messages.dart';

/// Demo notifications with the server's own wording, by patient or doctor id.
class DemoNotifications {
  DemoNotifications(this._live) {
    const time = Duration(hours: 1);
    add(
      '00000000-0000-0000-0000-000000000201',
      'direct_message',
      'You have a new message from your doctor. Open Doctor Chat to read it.',
      'لديك رسالة جديدة من طبيبك. افتح محادثة الطبيب لقراءتها.',
      ago: time,
    );
    add(
      '00000000-0000-0000-0000-000000000302',
      'direct_message',
      'You have a new message from a patient. Open Messages to read it.',
      'لديك رسالة جديدة من مريض. افتح الرسائل لقراءتها.',
      ago: time * 2,
    );
  }

  final DemoLive _live;
  final _all = <(String, Map<String, Object?>)>[];

  void add(String to, String kind, String en, String ar, {Object? conversationId, Object? appointmentId, Duration ago = Duration.zero}) {
    final id = '00000000-0000-0000-0004-${'${_all.length}'.padLeft(12, '0')}';
    _all.add((
      to,
      {
        'id': id,
        'kind': kind,
        'bodyEn': en,
        'bodyAr': ar,
        'conversationId': conversationId,
        'appointmentId': appointmentId,
        'createdAt': DateTime.now().toUtc().subtract(ago).toIso8601String(),
        'isRead': false,
      },
    ));
    _live.send(LiveHub.notifications, 'NotificationCreated', {'notificationId': id});
  }

  DemoAnswer? answer(String method, List<String> path, Map<String, Object?> user) {
    final me = user['patientId'] ?? user['doctorId'];
    final mine = [
      for (final (to, n) in _all.reversed)
        if (to == me) n,
    ];
    switch ((method, path)) {
      case ('GET', ['notifications']):
        return (200, {'items': mine, 'unread': mine.where((n) => n['isRead'] == false).length});
      case ('POST', ['notifications', final id, 'read']):
        final found = mine.where((n) => n['id'] == id).firstOrNull;
        if (found == null) return (404, {'status': 404, 'code': 'notification.not_found'});
        found['isRead'] = true;
        return (200, null);
      default:
        return null;
    }
  }
}
