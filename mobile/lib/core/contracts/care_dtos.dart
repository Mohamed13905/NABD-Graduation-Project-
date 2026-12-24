import 'enums.dart';
import 'json.dart';

class AttachmentDto {
  AttachmentDto.fromJson(Json j)
    : id = j.read('id'),
      fileName = j.read('fileName'),
      contentType = j.read('contentType'),
      sizeBytes = j.read('sizeBytes');

  final String id;
  final String fileName;
  final String contentType;
  final int sizeBytes;
}

/// One line of an AI conversation.
class ChatMessageDto {
  ChatMessageDto.fromJson(Json j)
    : id = j.read('id'),
      clientMessageId = j.read('clientMessageId'),
      role = parseWire(MessageRole.values, j.read('role')),
      kind = parseWire(MessageKind.values, j.read('kind')),
      text = j.read('text'),
      attachment = j.objectOrNull('attachment', AttachmentDto.fromJson),
      sentAt = j.utc('sentAt');

  final String id;
  final String? clientMessageId;
  final MessageRole role;
  final MessageKind kind;
  final String? text;
  final AttachmentDto? attachment;
  final DateTime sentAt;
}

/// `GET /conversations`: the patient's list.
class ConversationSummaryDto {
  ConversationSummaryDto.fromJson(Json j)
    : id = j.read('id'),
      specialtyKey = j.read('specialtyKey'),
      specialtyName = j.text('specialtyName'),
      status = parseWire(ConversationStatus.values, j.read('status')),
      isEmergency = j.read('isEmergency'),
      lastActivityAt = j.utc('lastActivityAt'),
      endedAt = j.utcOrNull('endedAt');

  final String id;
  final String specialtyKey;
  final LocalizedText specialtyName;
  final ConversationStatus status;
  final bool isEmergency;
  final DateTime lastActivityAt;
  final DateTime? endedAt;
}

/// One conversation as the patient sees it. It never holds an AI assessment.
class ConversationDto extends ConversationSummaryDto {
  ConversationDto.fromJson(super.j)
    : language = j.read('language'),
      hasAssessment = j.read('hasAssessment'),
      responseForPatient = j.read('responseForPatient'),
      messages = j.objects('messages', ChatMessageDto.fromJson),
      super.fromJson();

  final String language;

  /// An assessment is waiting for the doctor.
  final bool hasAssessment;

  /// Empty until a doctor decides.
  final String? responseForPatient;
  final List<ChatMessageDto> messages;
}

/// The answer to `POST /conversations/{id}/messages`.
class SentMessageDto {
  SentMessageDto.fromJson(Json j) : aiAvailable = j.read('aiAvailable'), conversation = j.object('conversation', ConversationDto.fromJson);

  /// False when the message is saved but has no answer. Send it again with the same clientMessageId.
  final bool aiAvailable;
  final ConversationDto conversation;
}

class ReviewDecisionDto {
  ReviewDecisionDto.fromJson(Json j)
    : action = parseWire(ReviewAction.values, j.read('action')),
      doctorId = j.read('doctorId'),
      at = j.utc('at'),
      reason = j.read('reason');

  final ReviewAction action;
  final String doctorId;
  final DateTime at;

  /// For staff only.
  final String? reason;
}

class ReviewSourceDto {
  ReviewSourceDto.fromJson(Json j) : fileName = j.read('fileName'), excerpt = j.read('excerpt');

  final String fileName;
  final String excerpt;
}

/// `GET /reviews` and `GET /reviews/{conversationId}`, for doctors only. The list leaves [messages] empty.
class ReviewDto {
  ReviewDto.fromJson(Json j)
    : conversationId = j.read('conversationId'),
      patientId = j.read('patientId'),
      patientName = j.text('patientName'),
      specialtyKey = j.read('specialtyKey'),
      specialtyName = j.text('specialtyName'),
      status = parseWire(ConversationStatus.values, j.read('status')),
      urgency = parseWire(Urgency.values, j.read('urgency')),
      isEmergency = j.read('isEmergency'),
      endedAt = j.utc('endedAt'),
      hasAiSummary = j.read('hasAiSummary'),
      summary = j.read('summary'),
      assessment = j.read('assessment'),
      aiResponse = j.read('aiResponse'),
      symptoms = j.strings('symptoms'),
      medicalHistory = j.strings('medicalHistory'),
      answers = j.strings('answers'),
      measurements = j.strings('measurements'),
      recommendations = j.strings('recommendations'),
      warningSigns = j.strings('warningSigns'),
      editedResponse = j.read('editedResponse'),
      decision = j.objectOrNull('decision', ReviewDecisionDto.fromJson),
      appointmentId = j.read('appointmentId'),
      acknowledgedAt = j.utcOrNull('acknowledgedAt'),
      rowVersion = j.read('rowVersion'),
      messages = j.objects('messages', ChatMessageDto.fromJson),
      sources = j.objects('sources', ReviewSourceDto.fromJson);

  final String conversationId;
  final String patientId;
  final LocalizedText patientName;
  final String specialtyKey;
  final LocalizedText specialtyName;
  final ConversationStatus status;
  final Urgency urgency;
  final bool isEmergency;
  final DateTime endedAt;
  final bool hasAiSummary;
  final String? summary;
  final String? assessment;

  /// The AI's original text for the patient. It never changes.
  final String? aiResponse;
  final List<String> symptoms;
  final List<String> medicalHistory;
  final List<String> answers;
  final List<String> measurements;
  final List<String> recommendations;
  final List<String> warningSigns;

  /// The doctor's own text, only when edited.
  final String? editedResponse;
  final ReviewDecisionDto? decision;
  final String? appointmentId;
  final DateTime? acknowledgedAt;

  /// Sent back with each action. An old one returns 409 `review.stale`.
  final String rowVersion;
  final List<ChatMessageDto> messages;
  final List<ReviewSourceDto> sources;
}
