import '../../../core/contracts/json.dart';

enum LabFlag { low, normal, high, noRange }

class LabTest {
  const LabTest(this.key, this.name, this.unit, this.about, {this.low, this.high});

  final String key;
  final LocalizedText name;
  final String unit;

  /// What it measures, in plain words.
  final LocalizedText about;
  final double? low;
  final double? high;

  static LabTest? of(String? key) => labTests.where((t) => t.key == key).firstOrNull;
}

// PLACEHOLDER: common adult ranges, the same list as on the website, and only a starting point for manual entry. Labs differ,
// so the patient can change each range to the one printed on the report. A clinician must approve this list before real use.
const labTests = [
  LabTest(
    'hemoglobin',
    LocalizedText(en: 'Hemoglobin', ar: 'الهيموجلوبين'),
    'g/dL',
    LocalizedText(en: 'carries oxygen in the blood', ar: 'ينقل الأكسجين في الدم'),
    low: 12,
    high: 17,
  ),
  LabTest(
    'wbc',
    LocalizedText(en: 'White blood cells', ar: 'كرات الدم البيضاء'),
    '10³/µL',
    LocalizedText(en: 'help the body fight infection', ar: 'تساعد الجسم على مقاومة العدوى'),
    low: 4,
    high: 11,
  ),
  LabTest(
    'platelets',
    LocalizedText(en: 'Platelets', ar: 'الصفائح الدموية'),
    '10³/µL',
    LocalizedText(en: 'help the blood clot', ar: 'تساعد على تجلط الدم'),
    low: 150,
    high: 450,
  ),
  LabTest(
    'glucose',
    LocalizedText(en: 'Fasting glucose', ar: 'سكر الدم الصائم'),
    'mg/dL',
    LocalizedText(en: 'blood sugar after fasting', ar: 'مستوى السكر بعد الصيام'),
    low: 70,
    high: 99,
  ),
  LabTest(
    'hba1c',
    LocalizedText(en: 'HbA1c', ar: 'السكر التراكمي'),
    '%',
    LocalizedText(en: 'average blood sugar over about three months', ar: 'متوسط السكر خلال ثلاثة أشهر تقريبًا'),
    high: 5.6,
  ),
  LabTest(
    'cholesterol',
    LocalizedText(en: 'Total cholesterol', ar: 'الكوليسترول الكلي'),
    'mg/dL',
    LocalizedText(en: 'all the cholesterol in the blood', ar: 'إجمالي الكوليسترول في الدم'),
    high: 199,
  ),
  LabTest(
    'ldl',
    LocalizedText(en: 'LDL', ar: 'الكوليسترول الضار LDL'),
    'mg/dL',
    LocalizedText(en: 'cholesterol that can build up in the arteries', ar: 'كوليسترول قد يتراكم في الشرايين'),
    high: 129,
  ),
  LabTest(
    'hdl',
    LocalizedText(en: 'HDL', ar: 'الكوليسترول النافع HDL'),
    'mg/dL',
    LocalizedText(en: 'cholesterol that helps clear the arteries', ar: 'كوليسترول يساعد على تنظيف الشرايين'),
    low: 40,
  ),
  LabTest(
    'triglycerides',
    LocalizedText(en: 'Triglycerides', ar: 'الدهون الثلاثية'),
    'mg/dL',
    LocalizedText(en: 'a type of fat in the blood', ar: 'نوع من الدهون في الدم'),
    high: 149,
  ),
  LabTest(
    'creatinine',
    LocalizedText(en: 'Creatinine', ar: 'الكرياتينين'),
    'mg/dL',
    LocalizedText(en: 'shows how the kidneys work', ar: 'يوضح أداء الكلى'),
    low: 0.6,
    high: 1.3,
  ),
  LabTest(
    'alt',
    LocalizedText(en: 'ALT', ar: 'إنزيم الكبد ALT'),
    'U/L',
    LocalizedText(en: 'a liver enzyme', ar: 'أحد إنزيمات الكبد'),
    low: 7,
    high: 56,
  ),
  LabTest(
    'tsh',
    LocalizedText(en: 'TSH', ar: 'هرمون الغدة الدرقية TSH'),
    'mIU/L',
    LocalizedText(en: 'shows how the thyroid works', ar: 'يوضح أداء الغدة الدرقية'),
    low: 0.4,
    high: 4,
  ),
];

/// A plain comparison with the range. The ends of the range count as normal.
LabFlag flagOf(double value, double? low, double? high) {
  if (low == null && high == null) return LabFlag.noRange;
  if (low != null && value < low) return LabFlag.low;
  return high != null && value > high ? LabFlag.high : LabFlag.normal;
}

/// Without a useless `.0`.
String numberText(double n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

String rangeText(double? low, double? high) => switch ((low, high)) {
  (final low?, final high?) => '${numberText(low)} – ${numberText(high)}',
  (null, final high?) => '≤ ${numberText(high)}',
  (final low?, null) => '≥ ${numberText(low)}',
  _ => '—',
};
