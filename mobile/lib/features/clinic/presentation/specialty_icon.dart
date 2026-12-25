import 'package:material_ui/material_ui.dart';

/// The closest icon to the one the website shows. The names come from the server.
IconData specialtyIcon(String name) => switch (name) {
  'Activity' => Icons.monitor_heart_outlined,
  'Baby' => Icons.child_care,
  'Bone' => Icons.healing_outlined,
  'Brain' => Icons.psychology_outlined,
  'Dumbbell' => Icons.sports_gymnastics,
  'Ear' => Icons.hearing,
  'Eye' => Icons.visibility_outlined,
  'Heart' => Icons.favorite_outline,
  'Pill' => Icons.medication_outlined,
  'ScanLine' => Icons.document_scanner_outlined,
  'Smile' => Icons.sentiment_satisfied_outlined,
  'Sparkles' => Icons.spa_outlined,
  'Stethoscope' => Icons.medical_services_outlined,
  _ => Icons.monitor_heart_outlined,
};
