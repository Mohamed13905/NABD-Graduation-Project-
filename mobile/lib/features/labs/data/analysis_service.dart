import '../../../core/files/picked_file.dart';

enum Modality { xray, ct, mri, ultrasound }

enum FindingFlag { normal, attention, unclear }

class ScanFinding {
  const ScanFinding(this.area, this.detail, this.flag);

  final String area;
  final String detail;
  final FindingFlag flag;
}

/// A structured reading of one scan, in the language that was asked for.
class ScanReport {
  const ScanReport({required this.findings, required this.summary, required this.nextStep});

  final List<ScanFinding> findings;
  final String summary;
  final String nextStep;
}

/// One value from a lab report. The app marks it normal or not from the range, never the AI.
class LabReading {
  const LabReading({this.key, required this.name, required this.value, required this.unit, this.low, this.high});

  /// Of a test in the app's own list, so its name follows the language.
  final String? key;
  final String name;
  final double value;
  final String unit;
  final double? low;
  final double? high;
}

/// The endpoints that read scans and lab reports. [PickedFile.toForm] gives the multipart body.
/// Both throw an ApiFailure, as every repository does.
abstract interface class AnalysisProvider {
  Future<ScanReport> scan(PickedFile file, Modality modality, String languageCode);
  Future<List<LabReading>> lab(PickedFile file, String languageCode);
}

/// Reads scans and lab reports.
class AnalysisService {
  const AnalysisService([this.provider]);

  // PLACEHOLDER: no radiology or lab-reading endpoint exists yet. Without a provider both calls return null, and the screens
  // say that nothing was analysed. They never invent a result. Give a provider in app.dart; no screen needs a change.
  final AnalysisProvider? provider;

  Future<ScanReport?> scan(PickedFile file, Modality modality, String languageCode) async => provider?.scan(file, modality, languageCode);

  Future<List<LabReading>?> lab(PickedFile file, String languageCode) async => provider?.lab(file, languageCode);
}
