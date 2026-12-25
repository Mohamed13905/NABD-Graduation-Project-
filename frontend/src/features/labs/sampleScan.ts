import type { Lang } from '../../api';
import type { ScanReport } from '../../services/analysisService';

// PLACEHOLDER: an invented report that shows the layout. Only shown on request, without a file, under a "SAMPLE ONLY" notice.
export const SAMPLE_SCAN: Record<Lang, ScanReport> = {
  en: {
    findings: [
      { area: 'Bones', detail: 'No visible fracture line.', flag: 'normal' },
      { area: 'Joint space', detail: 'Slightly narrower on the inner side.', flag: 'attention' },
      { area: 'Soft tissue', detail: 'The picture is not clear enough to describe.', flag: 'unclear' },
    ],
    summary: 'One area needs a closer look by a doctor.',
    nextStep: 'Show the scan to an orthopedic doctor.',
  },
  ar: {
    findings: [
      { area: 'العظام', detail: 'لا يظهر خط كسر.', flag: 'normal' },
      { area: 'مسافة المفصل', detail: 'أضيق قليلًا من الجهة الداخلية.', flag: 'attention' },
      { area: 'الأنسجة الرخوة', detail: 'الصورة غير واضحة بما يكفي لوصفها.', flag: 'unclear' },
    ],
    summary: 'توجد منطقة تحتاج إلى فحص أدق من الطبيب.',
    nextStep: 'اعرض الأشعة على طبيب عظام.',
  },
};
