/// Server enums. Their JSON names are snake case, as in docs/contracts/api.md.
library;

abstract interface class WireEnum {
  String get wire;
}

T parseWire<T extends WireEnum>(List<T> values, String raw) =>
    values.firstWhere((v) => v.wire == raw, orElse: () => throw FormatException('Unknown $T "$raw"'));

enum UserRole implements WireEnum {
  patient('patient'),
  doctor('doctor'),
  admin('admin'),
  platformAdmin('platform_admin');

  const UserRole(this.wire);
  @override
  final String wire;
}

enum SpecialtyModule implements WireEnum {
  none('none'),
  physicalTherapy('physical_therapy');

  const SpecialtyModule(this.wire);
  @override
  final String wire;
}

/// The seven statuses of an AI conversation, in the order it moves through them.
enum ConversationStatus implements WireEnum {
  inProgress('in_progress'),
  pendingDoctorReview('pending_doctor_review'),
  confirmed('confirmed'),
  edited('edited'),
  appointmentRequired('appointment_required'),
  appointmentPending('appointment_pending'),
  appointmentConfirmed('appointment_confirmed');

  const ConversationStatus(this.wire);
  @override
  final String wire;
}

enum Urgency implements WireEnum {
  routine('routine'),
  urgent('urgent'),
  emergency('emergency');

  const Urgency(this.wire);
  @override
  final String wire;
}

enum MessageRole implements WireEnum {
  patient('patient'),
  assistant('assistant'),
  system('system');

  const MessageRole(this.wire);
  @override
  final String wire;
}

enum MessageKind implements WireEnum {
  text('text'),
  question('question'),
  assessment('assessment'),
  outOfScope('out_of_scope'),
  noKnowledge('no_knowledge'),
  emergencyGuidance('emergency_guidance');

  const MessageKind(this.wire);
  @override
  final String wire;
}

/// The doctor's three review actions.
enum ReviewAction implements WireEnum {
  confirm('confirm_ai_response'),
  edit('edit_ai_response'),
  requestAppointment('request_patient_appointment');

  const ReviewAction(this.wire);
  @override
  final String wire;
}

enum AppointmentStatus implements WireEnum {
  held('held'),
  confirmed('confirmed'),
  completed('completed'),
  noShow('no_show'),
  cancelled('cancelled'),
  expired('expired');

  const AppointmentStatus(this.wire);
  @override
  final String wire;
}

enum PaymentMethod implements WireEnum {
  card('card'),
  wallet('wallet');

  const PaymentMethod(this.wire);
  @override
  final String wire;
}

enum PaymentStatus implements WireEnum {
  pending('pending'),
  paid('paid'),
  failed('failed'),
  refunded('refunded');

  const PaymentStatus(this.wire);
  @override
  final String wire;
}

/// What measured an exercise session. The server stores the name and the angles, never images.
enum TrackingEngine implements WireEnum {
  manual('manual'),
  mediaPipePose('media_pipe_pose'),
  moveNet('move_net'),
  yolo('yolo'),
  openCv('open_cv');

  const TrackingEngine(this.wire);
  @override
  final String wire;
}

/// A patient's place in the line. Someone who was not there can still be called later.
enum QueueStatus implements WireEnum {
  waiting('waiting'),
  inConsultation('in_consultation'),
  done('done'),
  skipped('skipped');

  const QueueStatus(this.wire);
  @override
  final String wire;
}

/// What an uploaded file or a requested test is.
enum DocumentKind implements WireEnum {
  lab('lab'),
  radiology('radiology'),
  document('document');

  const DocumentKind(this.wire);
  @override
  final String wire;
}

enum NotificationKind implements WireEnum {
  conversationReviewed('conversation_reviewed'),
  appointmentRequested('appointment_requested'),
  appointmentUpdated('appointment_updated'),
  paymentUpdated('payment_updated'),
  emergencyAlert('emergency_alert'),
  directMessage('direct_message'),
  recordUpdated('record_updated'),
  physioUpdated('physio_updated');

  const NotificationKind(this.wire);
  @override
  final String wire;
}

/// Receipt of a message between a patient and a doctor.
enum MessageStatus implements WireEnum {
  sent('sent'),
  delivered('delivered'),
  read('read');

  const MessageStatus(this.wire);
  @override
  final String wire;
}
