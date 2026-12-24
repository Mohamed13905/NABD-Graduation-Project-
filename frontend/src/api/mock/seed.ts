// DEMO DATA ONLY. People, phone numbers and figures are invented.
import type {
  AppNotification, Appointment, Article, Branch, ClinicSettings, StoredConversation, DirectMessage, Doctor, Exercise, ExercisePrescription, PatientDocument,
  PatientRecord, Payment, PhysioSession, QueueEntry, ReviewCase, Specialty, User, Visit,
} from '../types';
import { addDays, localDate } from './slots';

export interface StoredUser extends User {
  /** SHA-256, filled in when the mock starts. Not a production scheme. */
  passwordHash: string;
  verified: boolean;
}

export interface Db {
  seedDate: string;
  users: StoredUser[];
  specialties: Specialty[];
  branches: Branch[];
  doctors: Doctor[];
  patients: PatientRecord[];
  appointments: Appointment[];
  payments: Payment[];
  conversations: StoredConversation[];
  cases: ReviewCase[];
  notifications: (AppNotification & { userId: string })[];
  visits: Visit[];
  documents: PatientDocument[];
  queue: QueueEntry[];
  messages: DirectMessage[];
  articles: Article[];
  exercises: Exercise[];
  exercisePrescriptions: ExercisePrescription[];
  physioSessions: PhysioSession[];
  powerBiUrl: string;
  /** Set once an admin saves the clinic settings. */
  clinic?: ClinicSettings;
}

/** Shared by every seeded account, for local demos only. */
export const DEMO_PASSWORD = 'NabdDemo1!';

const sp = (key: string, nameEn: string, nameAr: string, icon: string, descriptionEn: string, descriptionAr: string, flags = {}): Specialty => ({
  key, nameEn, nameAr, icon, descriptionEn, descriptionAr, module: 'none', isActive: true, isBookable: true, aiEnabled: true, ...flags,
});

/** Booking only: there are no documents behind these, so the AI chat is off. */
const NO_AI = { aiEnabled: false };

const specialties: Specialty[] = [
  sp('dermatology', 'Dermatology', 'الجلدية', 'Sparkles', 'Skin, hair and laser care by consultants.', 'العناية بالجلد والشعر والليزر على يد استشاريين.'),
  sp('internal_medicine', 'Internal Medicine', 'الباطنة', 'Stethoscope', 'Comprehensive adult care and preventive checks.', 'رعاية شاملة للبالغين وفحوصات وقائية.'),
  sp('orthopedics', 'Orthopedics', 'العظام', 'Bone', 'Joints, spine and sports injuries.', 'المفاصل والعمود الفقري وإصابات الملاعب.'),
  sp('ent', 'ENT', 'الأنف والأذن والحنجرة', 'Ear', 'Ear, nose and throat care, including sinus conditions.', 'رعاية الأنف والأذن والحنجرة بما فيها الجيوب الأنفية.'),
  sp('physical_therapy', 'Physical Therapy', 'العلاج الطبيعي', 'Dumbbell', 'Recovery and rehabilitation with specialist therapists.', 'تأهيل وتعافٍ على يد أخصائيي العلاج الطبيعي.', { module: 'physical_therapy' }),
  sp('pediatrics', 'Pediatrics', 'طب الأطفال', 'Baby', 'Care for infants, children and teenagers.', 'رعاية الرضّع والأطفال والمراهقين.', NO_AI),
  sp('cardiology', 'Cardiology', 'القلب والأوعية الدموية', 'Heart', 'Heart and blood pressure check-ups and follow-up.', 'فحوصات ومتابعة القلب وضغط الدم.', NO_AI),
  sp('dentistry', 'Dentistry', 'طب الأسنان', 'Smile', 'Teeth and gum care, from check-ups to treatment.', 'العناية بالأسنان واللثة من الفحص إلى العلاج.', NO_AI),
  sp('ophthalmology', 'Ophthalmology', 'طب العيون', 'Eye', 'Eye exams, vision problems and eye diseases.', 'فحص العين ومشكلات الإبصار وأمراض العيون.', NO_AI),
  sp('neurology', 'Neurology', 'المخ والأعصاب', 'Brain', 'Headache, epilepsy and nerve conditions.', 'الصداع والصرع وأمراض الأعصاب.', NO_AI),
  sp('obstetrics_gynecology', 'Obstetrics & Gynecology', 'النساء والتوليد', 'Flower2', 'Women’s health, pregnancy and childbirth care.', 'صحة المرأة ورعاية الحمل والولادة.', NO_AI),
  sp('urology', 'Urology', 'المسالك البولية', 'Droplets', 'Kidney, bladder and urinary tract conditions.', 'أمراض الكلى والمثانة والمسالك البولية.', NO_AI),
  sp('psychiatry', 'Psychiatry', 'الطب النفسي', 'HandHeart', 'Confidential care for mood, anxiety and sleep.', 'رعاية بخصوصية تامة للمزاج والقلق والنوم.', NO_AI),
  sp('general_surgery', 'General Surgery', 'الجراحة العامة', 'Slice', 'Surgical consultations and follow-up after surgery.', 'استشارات جراحية ومتابعة ما بعد العمليات.', NO_AI),
  sp('radiology_labs', 'AI Radiology & Lab Analysis', 'الأشعة والتحاليل الذكية', 'ScanLine', 'Upload an X-ray, MRI or lab image for doctor review.', 'ارفع صورة أشعة أو رنين أو تحليل ليراجعها الطبيب.', { isBookable: false, aiEnabled: false }),
];

const branches: Branch[] = [
  { id: 'b1', nameEn: 'Maadi Branch', nameAr: 'فرع المعادي', addressEn: '12 Road 9, Maadi, Cairo', addressAr: '12 شارع 9، المعادي، القاهرة', phone: '+20 2 5550 0001', isActive: true },
  { id: 'b2', nameEn: 'Nasr City Branch', nameAr: 'فرع مدينة نصر', addressEn: '45 Abbas El-Akkad, Nasr City', addressAr: '45 عباس العقاد، مدينة نصر', phone: '+20 2 5550 0002', isActive: true },
  { id: 'b3', nameEn: 'Heliopolis Branch', nameAr: 'فرع مصر الجديدة', addressEn: '8 El-Higaz St, Heliopolis', addressAr: '8 شارع الحجاز، مصر الجديدة', phone: '+20 2 5550 0003', isActive: true },
  { id: 'b4', nameEn: 'Sheikh Zayed Branch', nameAr: 'فرع الشيخ زايد', addressEn: 'Beverly Hills, Sheikh Zayed', addressAr: 'بيفرلي هيلز، الشيخ زايد', phone: '+20 2 5550 0004', isActive: true },
];

const doctors: Doctor[] = [
  { id: 'd1', nameEn: 'Dr. Sara Nabil', nameAr: 'د. سارة نبيل', specialtyKey: 'internal_medicine', titleEn: 'Consultant Internal Medicine', titleAr: 'استشاري الباطنة', bioEn: 'Mansoura University; diabetes and endocrinology fellowship.', bioAr: 'جامعة المنصورة؛ زمالة السكر والغدد الصماء.', fee: 500, years: 15, weekdays: [0, 2], isActive: true },
  { id: 'd2', nameEn: 'Dr. Hala Mansour', nameAr: 'د. هالة منصور', specialtyKey: 'dermatology', titleEn: 'Consultant Dermatology', titleAr: 'استشاري الأمراض الجلدية', bioEn: 'Ain Shams University; fellowship in laser and cosmetic dermatology.', bioAr: 'جامعة عين شمس؛ زمالة الليزر والتجميل.', fee: 400, years: 10, weekdays: [1, 3], isActive: true },
  { id: 'd3', nameEn: 'Dr. Youssef Fahmy', nameAr: 'د. يوسف فهمي', specialtyKey: 'ent', titleEn: 'Consultant ENT', titleAr: 'استشاري الأنف والأذن والحنجرة', bioEn: 'Alexandria University; fellowship in endoscopic sinus surgery.', bioAr: 'جامعة الإسكندرية؛ زمالة جراحات الجيوب الأنفية بالمنظار.', fee: 450, years: 12, weekdays: [6, 1], isActive: true },
  { id: 'd4', nameEn: 'Dr. Ahmed Mahmoud', nameAr: 'د. أحمد محمود', specialtyKey: 'orthopedics', titleEn: 'Consultant Orthopedic Surgery', titleAr: 'استشاري جراحة العظام', bioEn: 'Cairo University; sports injury and joint replacement fellowship.', bioAr: 'جامعة القاهرة؛ زمالة إصابات الملاعب وتغيير المفاصل.', fee: 450, years: 12, weekdays: [0, 2], isActive: true },
  { id: 'd5', nameEn: 'Dr. Dina Ashraf', nameAr: 'د. دينا أشرف', specialtyKey: 'internal_medicine', titleEn: 'Consultant Internal Medicine', titleAr: 'استشاري الباطنة', bioEn: 'Cairo University; fellowship in gastroenterology.', bioAr: 'جامعة القاهرة؛ زمالة الجهاز الهضمي.', fee: 400, years: 9, weekdays: [6, 0, 1, 2, 3, 4], isActive: true },
  { id: 'd6', nameEn: 'Dr. Mariam Adel', nameAr: 'د. مريم عادل', specialtyKey: 'physical_therapy', titleEn: 'Physical Therapy Specialist', titleAr: 'أخصائي العلاج الطبيعي', bioEn: 'Cairo University; sports rehabilitation specialist.', bioAr: 'جامعة القاهرة؛ أخصائية تأهيل إصابات الملاعب.', fee: 350, years: 8, weekdays: [1, 4], isActive: true },
  { id: 'd7', nameEn: 'Dr. Nour Samy', nameAr: 'د. نور سامي', specialtyKey: 'pediatrics', titleEn: 'Consultant Pediatrics', titleAr: 'استشاري طب الأطفال', bioEn: 'Cairo University; newborn care fellowship.', bioAr: 'جامعة القاهرة؛ زمالة رعاية حديثي الولادة.', fee: 400, years: 11, weekdays: [0, 3], isActive: true },
  { id: 'd8', nameEn: 'Dr. Karim Lotfy', nameAr: 'د. كريم لطفي', specialtyKey: 'cardiology', titleEn: 'Consultant Cardiology', titleAr: 'استشاري أمراض القلب', bioEn: 'Ain Shams University; echocardiography fellowship.', bioAr: 'جامعة عين شمس؛ زمالة الموجات الصوتية على القلب.', fee: 600, years: 16, weekdays: [1, 4], isActive: true },
  { id: 'd9', nameEn: 'Dr. Rana Fouad', nameAr: 'د. رنا فؤاد', specialtyKey: 'dentistry', titleEn: 'Specialist Dentistry', titleAr: 'أخصائي طب الأسنان', bioEn: 'Alexandria University; restorative dentistry.', bioAr: 'جامعة الإسكندرية؛ علاج الأسنان التحفظي.', fee: 300, years: 7, weekdays: [6, 2], isActive: true },
  { id: 'd10', nameEn: 'Dr. Tarek Zaki', nameAr: 'د. طارق زكي', specialtyKey: 'ophthalmology', titleEn: 'Consultant Ophthalmology', titleAr: 'استشاري طب العيون', bioEn: 'Cairo University; retina fellowship.', bioAr: 'جامعة القاهرة؛ زمالة الشبكية.', fee: 450, years: 13, weekdays: [0, 3], isActive: true },
  { id: 'd11', nameEn: 'Dr. Salma Hegazy', nameAr: 'د. سلمى حجازي', specialtyKey: 'neurology', titleEn: 'Consultant Neurology', titleAr: 'استشاري المخ والأعصاب', bioEn: 'Mansoura University; headache and epilepsy fellowship.', bioAr: 'جامعة المنصورة؛ زمالة الصداع والصرع.', fee: 550, years: 14, weekdays: [2, 4], isActive: true },
  { id: 'd12', nameEn: 'Dr. Amira Saleh', nameAr: 'د. أميرة صالح', specialtyKey: 'obstetrics_gynecology', titleEn: 'Consultant Obstetrics & Gynecology', titleAr: 'استشاري النساء والتوليد', bioEn: 'Ain Shams University; high-risk pregnancy fellowship.', bioAr: 'جامعة عين شمس؛ زمالة الحمل عالي الخطورة.', fee: 500, years: 15, weekdays: [6, 1], isActive: true },
  { id: 'd13', nameEn: 'Dr. Omar Shawky', nameAr: 'د. عمر شوقي', specialtyKey: 'urology', titleEn: 'Consultant Urology', titleAr: 'استشاري المسالك البولية', bioEn: 'Mansoura University; endoscopic urology fellowship.', bioAr: 'جامعة المنصورة؛ زمالة مناظير المسالك.', fee: 450, years: 12, weekdays: [0, 2], isActive: true },
  { id: 'd14', nameEn: 'Dr. Laila Mourad', nameAr: 'د. ليلى مراد', specialtyKey: 'psychiatry', titleEn: 'Consultant Psychiatry', titleAr: 'استشاري الطب النفسي', bioEn: 'Cairo University; anxiety and mood disorders.', bioAr: 'جامعة القاهرة؛ اضطرابات القلق والمزاج.', fee: 500, years: 10, weekdays: [1, 3], isActive: true },
  { id: 'd15', nameEn: 'Dr. Hossam Badr', nameAr: 'د. حسام بدر', specialtyKey: 'general_surgery', titleEn: 'Consultant General Surgery', titleAr: 'استشاري الجراحة العامة', bioEn: 'Alexandria University; laparoscopic surgery fellowship.', bioAr: 'جامعة الإسكندرية؛ زمالة جراحات المناظير.', fee: 500, years: 18, weekdays: [2, 4], isActive: true },
];

const patient = (id: string, nameEn: string, nameAr: string, dob: string, gender: 'm' | 'f', bloodType: string, allergies: string[], chronic: string[], extra = {}): PatientRecord => ({
  id, nameEn, nameAr, dob, gender, bloodType, allergies, chronic, email: `${nameEn.toLowerCase().replace(/ /g, '.')}@nabd.test`, phone: '01000000000', area: '', ...extra,
});

const patients: PatientRecord[] = [
  patient('p1', 'Sara Atef', 'ساره عاطف', '1996-03-13', 'f', 'O+', ['Penicillin'], ['Hypertension'], {
    email: 'patient@nabd.test',
    insurance: { providerEn: 'Misr Health Care', providerAr: 'مصر للرعاية الصحية', policyNumber: 'MHC-204817', coveragePercent: 80, validUntil: '2027-12-31' },
  }),
  patient('p2', 'Mona Samir', 'منى سمير', '1984-06-03', 'f', 'A+', [], ['Type 2 diabetes']),
  patient('p3', 'Ahmed Hassan', 'أحمد حسن', '1978-09-21', 'm', 'B+', ['Sulfa drugs'], []),
  patient('p4', 'Layla Omar', 'ليلى عمر', '1996-01-30', 'f', 'AB+', ['Dust', 'Latex'], ['Asthma']),
  patient('p5', 'Hany Adel', 'هاني عادل', '2001-11-11', 'm', 'O-', [], []),
];

const user = (id: string, nameEn: string, nameAr: string, email: string, role: User['role'], link: Partial<User> = {}): StoredUser => ({
  id, nameEn, nameAr, email, role, verified: true, passwordHash: '', ...link,
});

const exercises: Exercise[] = [
  { key: 'shoulder_raise', nameEn: 'Shoulder raise', nameAr: 'رفع الكتف', instructionsEn: 'Stand straight and raise your arm to the side up to shoulder level, then lower it slowly.', instructionsAr: 'قف مستقيمًا وارفع ذراعك إلى الجانب حتى مستوى الكتف، ثم أنزلها ببطء.' },
  { key: 'squat', nameEn: 'Squat', nameAr: 'سكوات', instructionsEn: 'Keep your back straight and bend your knees as if sitting on a chair, then stand up.', instructionsAr: 'حافظ على استقامة ظهرك واثنِ ركبتيك كأنك تجلس على كرسي، ثم قف.' },
  { key: 'knee_extension', nameEn: 'Knee extension', nameAr: 'فرد الركبة', instructionsEn: 'Sit on a chair and straighten one knee fully, hold for a moment, then lower it.', instructionsAr: 'اجلس على كرسي وافرد ركبتك تمامًا، اثبت لحظة، ثم أنزلها.' },
  { key: 'neck_tilt', nameEn: 'Neck tilt', nameAr: 'ميل الرقبة', instructionsEn: 'Tilt your head slowly towards one shoulder, hold, then return to the centre.', instructionsAr: 'أمِل رأسك ببطء نحو أحد كتفيك، اثبت، ثم عد إلى المنتصف.' },
];

export function createSeed(now: Date): Db {
  const day = (n: number) => localDate(addDays(now, n));
  const at = (n: number, time: string) => new Date(`${day(n)}T${time}`).toISOString();
  const minutesAgo = (n: number) => new Date(now.getTime() - n * 60_000).toISOString();
  const appt = (id: string, p: PatientRecord, d: Doctor, startsAt: string, status: Appointment['status'], noteEn?: string, noteAr?: string): Appointment => ({
    id, patientId: p.id, patientNameEn: p.nameEn, patientNameAr: p.nameAr, doctorId: d.id, branchId: branches[0].id, startsAt, status, fee: d.fee, noteEn, noteAr,
  });
  const nextWorkday = (d: Doctor) => { let i = 1; while (!d.weekdays.includes(addDays(now, i).getDay())) i++; return i; };

  // Sixty days of history so the admin reports have something to show.
  const history: Appointment[] = [];
  const times = ['10:00', '10:30', '11:00', '12:00', '12:30', '13:30', '16:00'];
  for (let back = 60; back >= 1; back--) {
    const date = addDays(now, -back);
    if (date.getDay() === 5) continue;
    doctors.filter((d) => d.weekdays.includes(date.getDay())).forEach((d, di) => {
      const n = 2 + ((back + di) % 3);
      for (let k = 0; k < n; k++) {
        const roll = (back * 7 + di * 3 + k * 5) % 20;
        history.push(appt(`h${back}-${d.id}-${k}`, patients[1 + ((back + k + di) % 4)], d, at(-back, times[k]), roll === 0 ? 'NoShow' : roll === 1 ? 'Cancelled' : 'Attended'));
      }
    });
  }

  const review = (c: Partial<ReviewCase> & Pick<ReviewCase, 'id' | 'specialtyKey' | 'summary' | 'draft'>, p: PatientRecord): ReviewCase => ({
    kind: 'Triage', patientId: p.id, patientNameEn: p.nameEn, patientNameAr: p.nameAr, state: 'pending_doctor_review', urgency: 'routine', createdAt: minutesAgo(90),
    recommendations: [], warningSigns: [], sources: [], messages: [], attachments: [], rowVersion: '1', audit: [], ...c,
  });
  const said = (id: string, text: string, mins: number) => ({ id, role: 'patient' as const, kind: 'message' as const, text, at: minutesAgo(mins) });

  return {
    seedDate: localDate(now),
    users: [
      user('u1', patients[0].nameEn, patients[0].nameAr, 'patient@nabd.test', 'Patient', { patientId: 'p1' }),
      ...doctors.map((d) => user(`u-${d.id}`, d.nameEn, d.nameAr, `${d.nameEn.split(' ')[1].toLowerCase()}@nabd.test`, 'Doctor', { doctorId: d.id })),
      user('u-admin', 'Clinic Admin', 'إدارة العيادة', 'admin@nabd.test', 'Admin'),
    ],
    specialties: structuredClone(specialties),
    branches: structuredClone(branches),
    doctors: structuredClone(doctors),
    patients: structuredClone(patients),
    appointments: [
      ...history,
      appt('a-t1', patients[1], doctors[0], at(0, '09:00'), 'Confirmed', 'Follow-up', 'متابعة'),
      appt('a-t2', patients[2], doctors[0], at(0, '10:30'), 'Confirmed', 'New patient', 'مريض جديد'),
      appt('a-t3', patients[3], doctors[0], at(0, '12:00'), 'Confirmed', 'Review', 'مراجعة'),
      appt('a-t4', patients[4], doctors[5], at(0, '12:30'), 'Confirmed', 'Rehab follow-up', 'متابعة تأهيل'),
      appt('a-p1', patients[0], doctors[0], at(nextWorkday(doctors[0]), '12:00'), 'Confirmed'),
      appt('a-p0', patients[0], doctors[4], at(-37, '11:00'), 'Attended'),
    ],
    payments: [],
    conversations: [
      { id: 'cv1', patientId: 'p1', specialtyKey: 'dermatology', status: 'in_progress', isEmergency: false, isComplete: false, createdAt: minutesAgo(1500), messages: [
        { id: 'cv1-1', role: 'assistant', kind: 'question', text: 'أهلًا ساره. ما الذي أتى بك اليوم؟', at: minutesAgo(1500) },
        said('cv1-2', 'طفح جلدي بالذراع', 1499),
        { id: 'cv1-3', role: 'assistant', kind: 'question', text: 'هل لديك حساسية معروفة؟', at: minutesAgo(1499) },
      ] },
    ],
    cases: [
      review({ id: 'c-demo1', conversationId: 'cv-demo1', specialtyKey: 'internal_medicine', recommendations: ['قياس سكر الدم الصائم وفحص HbA1c', 'شرب كمية كافية من الماء حتى الزيارة'], summary: 'تذكر المريضة عطشًا زائدًا وتعبًا منذ أسبوعين. لم يُذكر قياس سكر حديث.', draft: 'نموذج مسودة: الأعراض المذكورة تحتاج إلى قياس سكر الدم ومراجعة الطبيب. هذا تقييم مبدئي وليس تشخيصًا.', messages: [said('m1', 'عندي عطش شديد وتعب بقالي أسبوعين', 95), said('m2', 'لا، لم أقس السكر مؤخرًا', 92)] }, patients[1]),
      review({ id: 'c-demo2', conversationId: 'cv-demo2', specialtyKey: 'internal_medicine', urgency: 'emergency', warningSigns: ['ألم بالصدر منذ ساعة'], createdAt: minutesAgo(7), summary: 'رصدت القواعد علامة خطر: ألم بالصدر.', draft: '', messages: [said('m3', 'عندي ألم بالصدر من ساعة', 7)] }, patients[2]),
      review({ id: 'c-lab', kind: 'Upload', titleEn: 'Lipid panel', titleAr: 'فحص الدهون', specialtyKey: 'internal_medicine', createdAt: minutesAgo(80), summary: '', draft: '', labs: [
        { test: 'LDL', value: '162 mg/dL', ref: '<130', flag: 'high' },
        { test: 'HDL', value: '48 mg/dL', ref: '>40', flag: 'normal' },
        { test: 'Troponin', value: '—', ref: '—', flag: 'missing' },
      ] }, patients[0]),
      review({ id: 'c-cbc', kind: 'Upload', titleEn: 'CBC', titleAr: 'CBC', specialtyKey: 'internal_medicine', state: 'confirmed', createdAt: at(-37, '12:00'), summary: '', draft: '', labs: [] }, patients[0]),
      review({ id: 'c-demo3', conversationId: 'cv-demo3', specialtyKey: 'orthopedics', recommendations: ['راحة وكمادات باردة', 'تجنب الجري لمدة أسبوع'], summary: 'يذكر المريض ألمًا بالركبة بعد الجري منذ ثلاثة أيام.', draft: 'نموذج مسودة: يُنصح بالراحة ومراجعة الطبيب إذا استمر الألم. هذا تقييم مبدئي وليس تشخيصًا.', messages: [said('m4', 'ركبتي بتوجعني بعد الجري من 3 أيام', 60)] }, patients[4]),
    ],
    notifications: [],
    visits: [
      { id: 'v1', patientId: 'p1', doctorId: 'd5', date: day(-37), diagnosisEn: 'Acute gastritis', diagnosisAr: 'التهاب المعدة الحاد', notes: 'تجنب الأطعمة الحارة', medications: [{ name: 'Omeprazole', dosage: '20 mg', frequency: 'once daily', duration: '14 days', instructions: 'before breakfast' }], tests: [{ name: 'H. pylori test', kind: 'lab' }] },
      { id: 'v2', patientId: 'p1', doctorId: 'd2', date: day(-52), diagnosisEn: 'Contact dermatitis', diagnosisAr: 'التهاب الجلد التماسي', notes: '', medications: [{ name: 'Hydrocortisone cream 1%', dosage: 'thin layer', frequency: 'twice daily', duration: '7 days', instructions: 'on affected area' }], tests: [] },
      { id: 'v3', patientId: 'p2', doctorId: 'd1', date: day(-29), diagnosisEn: 'Diabetes follow-up', diagnosisAr: 'متابعة السكر', notes: '', medications: [{ name: 'Metformin', dosage: '500 mg', frequency: 'twice daily', duration: '30 days', instructions: 'with meals' }], tests: [{ name: 'HbA1c', kind: 'lab' }] },
      { id: 'v5', patientId: 'p1', doctorId: 'd4', date: day(-95), diagnosisEn: 'Lower back strain', diagnosisAr: 'شد عضلي بالظهر', notes: 'تجنب حمل الأوزان الثقيلة', medications: [{ name: 'Ibuprofen 400 mg', dosage: '1 tablet', frequency: 'every 8 hours', duration: '5 days', instructions: 'after meals' }], tests: [{ name: 'Lumbar X-Ray', kind: 'radiology' }] },
      { id: 'v6', patientId: 'p3', doctorId: 'd3', date: day(-46), diagnosisEn: 'Chronic sinusitis', diagnosisAr: 'التهاب الجيوب المزمن', notes: 'غسول ملحي يوميًا', medications: [{ name: 'Amoxicillin', dosage: '1 g', frequency: 'twice daily', duration: '7 days', instructions: 'after meals' }], tests: [{ name: 'CT sinuses', kind: 'radiology' }] },
      { id: 'v7', patientId: 'p4', doctorId: 'd1', date: day(-70), diagnosisEn: 'Asthma review', diagnosisAr: 'مراجعة الربو', notes: 'تجنب المهيجات', medications: [{ name: 'Salbutamol inhaler', dosage: '2 puffs', frequency: 'when needed', duration: '30 days', instructions: 'shake before use' }], tests: [] },
      { id: 'v4', patientId: 'p5', doctorId: 'd4', date: day(-80), diagnosisEn: 'Knee ligament sprain', diagnosisAr: 'التواء رباط الركبة', notes: '', medications: [{ name: 'Diclofenac gel', dosage: 'thin layer', frequency: '3 times daily', duration: '10 days', instructions: 'massage gently' }], tests: [{ name: 'Knee MRI', kind: 'radiology' }] },
    ],
    documents: [{ id: 'doc1', patientId: 'p1', createdAt: at(-37, '12:00'), attachment: { id: 'f1', name: 'CBC_demo.pdf', kind: 'file' } }],
    queue: [
      { id: 'q1', number: 1, doctorId: 'd1', patientId: 'p2', patientNameEn: 'Mona Samir', patientNameAr: 'منى سمير', status: 'Waiting' },
      { id: 'q2', number: 2, doctorId: 'd1', patientId: 'p1', patientNameEn: 'Sara Atef', patientNameAr: 'ساره عاطف', status: 'Waiting' },
      { id: 'q3', number: 3, doctorId: 'd1', patientId: 'p3', patientNameEn: 'Ahmed Hassan', patientNameAr: 'أحمد حسن', status: 'Waiting' },
      { id: 'q4', number: 4, doctorId: 'd1', patientId: 'p4', patientNameEn: 'Layla Omar', patientNameAr: 'ليلى عمر', status: 'Waiting' },
      { id: 'q5', number: 5, doctorId: 'd1', patientId: 'p5', patientNameEn: 'Hany Adel', patientNameAr: 'هاني عادل', status: 'Waiting' },
    ],
    messages: [{ id: 'dm1', patientId: 'p1', doctorId: 'd1', from: 'Doctor', text: 'مرحبًا سارة، كيف حالك بعد الدواء الجديد؟', at: minutesAgo(600) }],
    articles: [
      { id: 'ar1', specialtyKey: 'dermatology', authorId: 'd2', createdAt: at(-18, '10:00'), titleEn: 'Winter skin care essentials', titleAr: 'أساسيات العناية بالبشرة في الشتاء', excerptEn: 'Simple habits that keep skin hydrated and calm when the weather turns dry.', excerptAr: 'عادات بسيطة تحافظ على ترطيب البشرة وهدوئها عند جفاف الطقس.', bodyEn: 'Cold air and indoor heating strip moisture from the skin. Use a gentle cleanser, apply moisturizer within minutes of bathing, and keep showers short and lukewarm.\n\nSee a dermatologist if you notice persistent redness, cracking or itching that does not improve in two weeks.', bodyAr: 'الهواء البارد والتدفئة الداخلية يسحبان رطوبة الجلد. استخدم غسولًا لطيفًا، وضع المرطب بعد الاستحمام مباشرة، واجعل الاستحمام قصيرًا بماء فاتر.\n\nاستشر طبيب الجلدية إذا لاحظت احمرارًا أو تشققًا أو حكة مستمرة لا تتحسن خلال أسبوعين.' },
      { id: 'ar2', specialtyKey: 'orthopedics', authorId: 'd4', createdAt: at(-21, '10:00'), titleEn: 'Managing back pain at the desk', titleAr: 'التعامل مع آلام الظهر أثناء العمل المكتبي', excerptEn: 'Posture, movement breaks and when back pain needs a check-up.', excerptAr: 'وضعية الجلوس وفترات الحركة ومتى تحتاج آلام الظهر إلى فحص.', bodyEn: 'Sit with your feet flat, screen at eye level and lower back supported. Stand and move for a few minutes every hour.\n\nPain with numbness, weakness or night pain should be evaluated by an orthopedic doctor.', bodyAr: 'اجلس وقدماك على الأرض والشاشة بمستوى العين وظهرك مدعوم. قف وتحرك بضع دقائق كل ساعة.\n\nالألم المصحوب بتنميل أو ضعف أو ألم ليلي يستدعي تقييم طبيب العظام.' },
      { id: 'ar3', specialtyKey: 'ent', authorId: 'd3', createdAt: at(-24, '10:00'), titleEn: 'Understanding sinusitis', titleAr: 'فهم التهاب الجيوب الأنفية', excerptEn: 'Causes, home care and warning signs of sinus infection.', excerptAr: 'الأسباب والعناية المنزلية وعلامات التحذير لالتهاب الجيوب.', bodyEn: 'Sinusitis often follows a cold. Steam, saline rinses and rest help many mild cases.\n\nSeek care for high fever, severe facial pain or symptoms lasting more than ten days.', bodyAr: 'يأتي التهاب الجيوب غالبًا بعد نزلة برد. يساعد البخار والغسول الملحي والراحة في كثير من الحالات الخفيفة.\n\nاطلب الرعاية عند ارتفاع الحرارة أو ألم الوجه الشديد أو استمرار الأعراض أكثر من عشرة أيام.' },
    ],
    exercises: structuredClone(exercises),
    exercisePrescriptions: [
      { id: 'ep1', patientId: 'p1', doctorId: 'd6', exerciseKey: 'shoulder_raise', sets: 3, reps: 10 },
      { id: 'ep2', patientId: 'p1', doctorId: 'd6', exerciseKey: 'knee_extension', sets: 3, reps: 12 },
      { id: 'ep3', patientId: 'p5', doctorId: 'd6', exerciseKey: 'squat', sets: 3, reps: 10 },
    ],
    physioSessions: [{ id: 'ps1', patientId: 'p5', prescriptionId: 'ep3', exerciseKey: 'squat', completedAt: at(-1, '18:00'), setsDone: 3, repsDone: 30, painLevel: 2 }],
    powerBiUrl: '',
  };
}
