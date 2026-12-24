import 'care_dtos.dart';
import 'enums.dart';
import 'json.dart';

class MessagePreviewDto {
  MessagePreviewDto.fromJson(Json j)
    : text = j.read('text'),
      isFromDoctor = j.read('isFromDoctor'),
      attachment = j.objectOrNull('attachment', AttachmentDto.fromJson);

  final String text;
  final bool isFromDoctor;
  final AttachmentDto? attachment;
}

/// `GET /messages/threads`: a patient and a doctor who may write to each other.
class MessageThreadDto {
  MessageThreadDto.fromJson(Json j)
    : patientId = j.read('patientId'),
      doctorId = j.read('doctorId'),
      patientName = j.text('patientName'),
      doctorName = j.text('doctorName'),
      lastMessageAt = j.utcOrNull('lastMessageAt'),
      unread = j.read('unread'),
      lastMessage = j.objectOrNull('lastMessage', MessagePreviewDto.fromJson);

  final String patientId;
  final String doctorId;
  final LocalizedText patientName;
  final LocalizedText doctorName;
  final DateTime? lastMessageAt;
  final int unread;
  final MessagePreviewDto? lastMessage;
}

/// `GET /messages`: one message between a patient and a doctor.
class DirectMessageDto {
  DirectMessageDto.fromJson(Json j)
    : id = j.read('id'),
      patientId = j.read('patientId'),
      doctorId = j.read('doctorId'),
      isFromDoctor = j.read('isFromDoctor'),
      text = j.read('text'),
      attachment = j.objectOrNull('attachment', AttachmentDto.fromJson),
      sentAt = j.utc('sentAt'),
      deliveredAt = j.utcOrNull('deliveredAt'),
      readAt = j.utcOrNull('readAt'),
      status = parseWire(MessageStatus.values, j.read('status'));

  DirectMessageDto._moved(DirectMessageDto m, this.status, this.deliveredAt, this.readAt)
    : id = m.id,
      patientId = m.patientId,
      doctorId = m.doctorId,
      isFromDoctor = m.isFromDoctor,
      text = m.text,
      attachment = m.attachment,
      sentAt = m.sentAt;

  /// The message after a receipt. It only moves forward, so a late "delivered" cannot undo "read".
  DirectMessageDto withReceipt({DateTime? deliveredAt, DateTime? readAt}) {
    if (status == MessageStatus.read) return this;
    if (readAt != null) return DirectMessageDto._moved(this, MessageStatus.read, this.deliveredAt ?? readAt, readAt);
    if (deliveredAt != null) return DirectMessageDto._moved(this, MessageStatus.delivered, this.deliveredAt ?? deliveredAt, null);
    return this;
  }

  final String id;
  final String patientId;
  final String doctorId;
  final bool isFromDoctor;
  final String text;
  final AttachmentDto? attachment;
  final DateTime sentAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final MessageStatus status;
}
