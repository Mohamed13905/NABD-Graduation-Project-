import 'enums.dart';
import 'json.dart';

/// `GET /queue/mine`: the patient's own place today. It says nothing about the others except how many are ahead.
class MyTicketDto {
  MyTicketDto.fromJson(Json j)
    : id = j.read('id'),
      number = j.read('number'),
      status = parseWire(QueueStatus.values, j.read('status')),
      ahead = j.read('ahead'),
      servingNumber = j.read('servingNumber'),
      appointmentId = j.read('appointmentId'),
      doctorName = j.text('doctorName');

  final String id;
  final int number;
  final QueueStatus status;
  final int ahead;

  /// The number with the doctor now, or null while the doctor is free.
  final int? servingNumber;
  final String appointmentId;
  final LocalizedText doctorName;
}

/// `GET /queue`: one patient in the doctor's line today.
class QueueEntryDto {
  QueueEntryDto.fromJson(Json j)
    : id = j.read('id'),
      number = j.read('number'),
      status = parseWire(QueueStatus.values, j.read('status')),
      startsAt = j.utc('startsAt'),
      patientId = j.read('patientId'),
      patientName = j.text('patientName');

  final String id;
  final int number;
  final QueueStatus status;
  final DateTime startsAt;
  final String patientId;
  final LocalizedText patientName;
}
