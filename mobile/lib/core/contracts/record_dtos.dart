import 'care_dtos.dart';
import 'enums.dart';
import 'json.dart';

/// `GET /profile`: the patient's own details.
class ProfileDto {
  ProfileDto.fromJson(Json j)
    : name = j.text('name'),
      dateOfBirth = DateTime.parse(j.read('dateOfBirth')),
      phone = j.read('phone'),
      area = j.read('area'),
      bloodType = j.read('bloodType'),
      allergies = j.strings('allergies'),
      chronic = j.strings('chronic'),
      insurance = j.objectOrNull('insurance', InsuranceDto.fromJson);

  final LocalizedText name;

  /// A calendar day, without a time zone.
  final DateTime dateOfBirth;
  final String? phone;
  final String? area;
  final String? bloodType;
  final List<String> allergies;
  final List<String> chronic;

  /// Only the clinic changes it.
  final InsuranceDto? insurance;
}

class InsuranceDto {
  InsuranceDto.fromJson(Json j)
    : provider = j.text('provider'),
      policyNumber = j.read('policyNumber'),
      coveragePercent = j.read('coveragePercent'),
      validUntil = DateTime.parse(j.read('validUntil'));

  final LocalizedText provider;
  final String policyNumber;
  final int coveragePercent;

  /// The last day it is valid.
  final DateTime validUntil;
}

/// `GET /prescriptions`: what a doctor wrote after a visit.
class PrescriptionDto {
  PrescriptionDto.fromJson(Json j)
    : id = j.read('id'),
      doctorName = j.text('doctorName'),
      specialtyKey = j.read('specialtyKey'),
      issuedAt = j.utc('issuedAt'),
      diagnosis = j.read('diagnosis'),
      notes = j.read('notes'),
      medications = j.objects('medications', MedicationDto.fromJson),
      tests = j.objects('tests', OrderedTestDto.fromJson);

  final String id;
  final LocalizedText doctorName;
  final String specialtyKey;
  final DateTime issuedAt;
  final String diagnosis;
  final String? notes;
  final List<MedicationDto> medications;
  final List<OrderedTestDto> tests;
}

class MedicationDto {
  MedicationDto.fromJson(Json j)
    : name = j.read('name'),
      dosage = j.read('dosage'),
      frequency = j.read('frequency'),
      duration = j.read('duration'),
      instructions = j.read('instructions');

  final String name;
  final String dosage;
  final String frequency;
  final String? duration;
  final String? instructions;
}

class OrderedTestDto {
  OrderedTestDto.fromJson(Json j) : name = j.read('name'), kind = parseWire(DocumentKind.values, j.read('kind'));

  final String name;
  final DocumentKind kind;
}

/// `GET /documents`: a file the patient uploaded.
class DocumentDto {
  DocumentDto.fromJson(Json j)
    : file = AttachmentDto.fromJson(j),
      kind = parseWire(DocumentKind.values, j.read('kind')),
      specialtyKey = j.read('specialtyKey'),
      patientNote = j.read('patientNote'),
      doctorComment = j.read('doctorComment'),
      createdAt = j.utc('createdAt');

  final AttachmentDto file;
  final DocumentKind kind;

  /// The specialty whose doctors may open it. Without one, only the patient sees it.
  final String? specialtyKey;
  final String? patientNote;
  final String? doctorComment;
  final DateTime createdAt;
}
