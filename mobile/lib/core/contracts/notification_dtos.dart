import 'enums.dart';
import 'json.dart';

/// `GET /notifications`: the user's latest 50, newest first, and how many are unread in all.
class NotificationListDto {
  NotificationListDto.fromJson(Json j) : items = j.objects('items', NotificationDto.fromJson), unread = j.read('unread');

  final List<NotificationDto> items;
  final int unread;
}

/// The text never holds medical details.
class NotificationDto {
  NotificationDto.fromJson(Json j)
    : id = j.read('id'),
      kind = parseWire(NotificationKind.values, j.read('kind')),
      body = j.text('body'),
      conversationId = j.read('conversationId'),
      createdAt = j.utc('createdAt'),
      isRead = j.read('isRead');

  final String id;
  final NotificationKind kind;
  final LocalizedText body;
  final String? conversationId;
  final DateTime createdAt;
  final bool isRead;
}
