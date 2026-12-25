import 'analysis_service.dart';

/// PLACEHOLDER: an invented report that shows the layout. Only shown on request, without a file, under a "SAMPLE ONLY" notice.
ScanReport sampleScan(String languageCode) => languageCode == 'ar'
    ? const ScanReport(
        findings: [
          ScanFinding('العظام', 'لا يظهر خط كسر.', FindingFlag.normal),
          ScanFinding('مسافة المفصل', 'أضيق قليلًا من الجهة الداخلية.', FindingFlag.attention),
          ScanFinding('الأنسجة الرخوة', 'الصورة غير واضحة بما يكفي لوصفها.', FindingFlag.unclear),
        ],
        summary: 'توجد منطقة تحتاج إلى فحص أدق من الطبيب.',
        nextStep: 'اعرض الأشعة على طبيب عظام.',
      )
    : const ScanReport(
        findings: [
          ScanFinding('Bones', 'No visible fracture line.', FindingFlag.normal),
          ScanFinding('Joint space', 'Slightly narrower on the inner side.', FindingFlag.attention),
          ScanFinding('Soft tissue', 'The picture is not clear enough to describe.', FindingFlag.unclear),
        ],
        summary: 'One area needs a closer look by a doctor.',
        nextStep: 'Show the scan to an orthopedic doctor.',
      );
