export type LabFlag = 'low' | 'normal' | 'high' | 'no_range';

export interface LabTest { key: string; nameEn: string; nameAr: string; unit: string; low?: number; high?: number; aboutEn: string; aboutAr: string }

// PLACEHOLDER: common adult ranges, only a starting point for manual entry. Labs differ, so the patient can change
// each range to the one printed on the report. A clinician must approve this list before real use.
export const LAB_TESTS: LabTest[] = [
  { key: 'hemoglobin', nameEn: 'Hemoglobin', nameAr: 'الهيموجلوبين', unit: 'g/dL', low: 12, high: 17, aboutEn: 'carries oxygen in the blood', aboutAr: 'ينقل الأكسجين في الدم' },
  { key: 'wbc', nameEn: 'White blood cells', nameAr: 'كرات الدم البيضاء', unit: '10³/µL', low: 4, high: 11, aboutEn: 'help the body fight infection', aboutAr: 'تساعد الجسم على مقاومة العدوى' },
  { key: 'platelets', nameEn: 'Platelets', nameAr: 'الصفائح الدموية', unit: '10³/µL', low: 150, high: 450, aboutEn: 'help the blood clot', aboutAr: 'تساعد على تجلط الدم' },
  { key: 'glucose', nameEn: 'Fasting glucose', nameAr: 'سكر الدم الصائم', unit: 'mg/dL', low: 70, high: 99, aboutEn: 'blood sugar after fasting', aboutAr: 'مستوى السكر بعد الصيام' },
  { key: 'hba1c', nameEn: 'HbA1c', nameAr: 'السكر التراكمي', unit: '%', high: 5.6, aboutEn: 'average blood sugar over about three months', aboutAr: 'متوسط السكر خلال ثلاثة أشهر تقريبًا' },
  { key: 'cholesterol', nameEn: 'Total cholesterol', nameAr: 'الكوليسترول الكلي', unit: 'mg/dL', high: 199, aboutEn: 'all the cholesterol in the blood', aboutAr: 'إجمالي الكوليسترول في الدم' },
  { key: 'ldl', nameEn: 'LDL', nameAr: 'الكوليسترول الضار LDL', unit: 'mg/dL', high: 129, aboutEn: 'cholesterol that can build up in the arteries', aboutAr: 'كوليسترول قد يتراكم في الشرايين' },
  { key: 'hdl', nameEn: 'HDL', nameAr: 'الكوليسترول النافع HDL', unit: 'mg/dL', low: 40, aboutEn: 'cholesterol that helps clear the arteries', aboutAr: 'كوليسترول يساعد على تنظيف الشرايين' },
  { key: 'triglycerides', nameEn: 'Triglycerides', nameAr: 'الدهون الثلاثية', unit: 'mg/dL', high: 149, aboutEn: 'a type of fat in the blood', aboutAr: 'نوع من الدهون في الدم' },
  { key: 'creatinine', nameEn: 'Creatinine', nameAr: 'الكرياتينين', unit: 'mg/dL', low: 0.6, high: 1.3, aboutEn: 'shows how the kidneys work', aboutAr: 'يوضح أداء الكلى' },
  { key: 'alt', nameEn: 'ALT', nameAr: 'إنزيم الكبد ALT', unit: 'U/L', low: 7, high: 56, aboutEn: 'a liver enzyme', aboutAr: 'أحد إنزيمات الكبد' },
  { key: 'tsh', nameEn: 'TSH', nameAr: 'هرمون الغدة الدرقية TSH', unit: 'mIU/L', low: 0.4, high: 4, aboutEn: 'shows how the thyroid works', aboutAr: 'يوضح أداء الغدة الدرقية' },
];

/** A plain comparison with the range. The ends of the range count as normal. */
export function flagOf(value: number, low?: number, high?: number): LabFlag {
  if (low === undefined && high === undefined) return 'no_range';
  if (low !== undefined && value < low) return 'low';
  return high !== undefined && value > high ? 'high' : 'normal';
}

export const rangeText = (low?: number, high?: number) =>
  low !== undefined && high !== undefined ? `${low} – ${high}` : high !== undefined ? `≤ ${high}` : low !== undefined ? `≥ ${low}` : '—';
