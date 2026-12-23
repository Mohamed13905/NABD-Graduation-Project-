/**
 * In-browser stand-in for the ASP.NET Core API (docs/contracts/api.md).
 * It applies the same rules the backend must: roles, the review gate, red flags, slot holds.
 * It is not a security boundary, because everything here runs in the visitor's browser.
 */
import {
  ApiError, type AppNotification, type Appointment, type CaseState, type NotificationKind, type ReviewAction, type Article, type Attachment, type Branch, type Conversation, type ConversationStatus, type StoredConversation, type DayStats, type DirectMessage, type Doctor,
  type DocumentKind, type Exercise, type ExercisePrescription, type Lang, type MessageThread, type PatientCase, type PatientDocument, type PatientRecord,
  type Payment, type PaymentMethod, type PhysioSession, type QueueEntry, type SessionInput, type ReviewCase, type Role, type Slot, type Specialty,
  type TriageMessage, type User, type Visit, type AdminDoctor, type ClinicSettings, type DoctorHours, type DoctorInput,
} from '../types';
import { applyCaseAction, byPriority, releasedText } from './caseMachine';
import { isRedFlag } from './redflags';
import type { Db, StoredUser } from './seed';
import { blocksSlot, HOLD_MINUTES, localDate, slotsFor, workingDates } from './slots';
import { hash, liveUrl, load, notify, rememberUrl, save, subscribe } from './store';

const SESSION = 'nabd.mock.session';
export const MOCK_OTP = '123456';
const MAX_FILE_MB = 10;

const id = () => crypto.randomUUID();
const now = () => new Date().toISOString();
const clone = <T,>(v: T): T => structuredClone(v);
const pause = () => new Promise((r) => setTimeout(r, import.meta.env.MODE === 'test' ? 0 : 150));

const publicUser = (u: StoredUser): User => ({
  id: u.id, nameEn: u.nameEn, nameAr: u.nameAr, email: u.email, role: u.role, patientId: u.patientId, doctorId: u.doctorId,
});

function currentUser(db: Db): StoredUser | undefined {
  const userId = sessionStorage.getItem(SESSION) ?? localStorage.getItem(SESSION);
  return db.users.find((u) => u.id === userId);
}

function requireRole(db: Db, ...roles: Role[]): StoredUser {
  const u = currentUser(db);
  if (!u) throw new ApiError(401, 'Please sign in.');
  if (!roles.includes(u.role)) throw new ApiError(403, 'You do not have access to this.');
  return u;
}
const patientId = (db: Db) => requireRole(db, 'Patient').patientId!;
const doctorOf = (db: Db): Doctor => find(db.doctors, requireRole(db, 'Doctor').doctorId!);

function find<T extends { id: string }>(list: T[], key: string): T {
  const item = list.find((x) => x.id === key);
  if (!item) throw new ApiError(404, 'Not found.');
  return item;
}

/** Direct messages written to the signed-in user. */
function received(db: Db): DirectMessage[] {
  const u = requireRole(db, 'Patient', 'Doctor');
  return db.messages.filter((m) => (u.role === 'Patient' ? m.patientId === u.patientId && m.from === 'Doctor' : m.doctorId === u.doctorId && m.from === 'Patient'));
}

async function read<T>(fn: (db: Db) => T): Promise<T> {
  await pause();
  return clone(fn(await load()));
}

async function write<T>(fn: (db: Db) => T): Promise<T> {
  await pause();
  const result = clone(fn(await load()));
  save();
  notify();
  return result;
}

const withUrl = (a: Attachment): Attachment => ({ ...a, url: liveUrl(a.id) });
const withUrls = (m: TriageMessage): TriageMessage => (m.attachment ? { ...m, attachment: withUrl(m.attachment) } : m);

const TYPES: Record<Attachment['kind'], RegExp> = {
  image: /^image\/(jpeg|png|webp)$/, voice: /^audio\//, video: /^video\/(mp4|webm|quicktime)$/, file: /^application\/pdf$/,
};

/** Checks type and size, then returns the stored description of the file. */
export function toAttachment(file: File, durationSec?: number): Attachment {
  const kind = (Object.keys(TYPES) as Attachment['kind'][]).find((k) => TYPES[k].test(file.type));
  if (!kind) throw new ApiError(400, 'This file type is not supported. Use JPG, PNG, WebP, MP4, WebM or PDF.');
  if (file.size > MAX_FILE_MB * 1024 * 1024) throw new ApiError(400, 'The file is larger than 10 MB.');
  const a: Attachment = { id: id(), name: file.name, kind, durationSec };
  if (typeof URL.createObjectURL === 'function') {
    // The upload to the server reads the file back from this address.
    a.url = URL.createObjectURL(file);
    rememberUrl(a.id, a.url);
  }
  return a;
}

const TEXT = {
  emergency: {
    en: 'This may be an emergency. Call 123 or go to the nearest emergency room now. This chat has stopped, and our medical team has been alerted.',
    ar: 'قد تكون هذه حالة طارئة. اتصل بـ 123 أو توجه إلى أقرب طوارئ الآن. توقفت هذه المحادثة وتم تنبيه فريقنا الطبي.',
  },
  file: { en: 'File received. It will be attached to your case for the doctor.', ar: 'تم استلام الملف وسيُرفق بحالتك للطبيب.' },
  voice: { en: 'Voice note received. Could you also describe the main symptom in text?', ar: 'تم استلام الرسالة الصوتية. هل يمكنك وصف العرض الرئيسي كتابةً؟' },
  hello: { en: 'Hello {name}. What brings you in today?', ar: 'أهلًا {name}. ما الذي أتى بك اليوم؟' },
  enough: {
    en: 'Thank you. I have enough to prepare your case. Send it to the doctor, or add anything else first.',
    ar: 'شكرًا لك. لدي ما يكفي لتجهيز حالتك. أرسلها إلى الطبيب، أو أضف أي تفاصيل أخرى أولًا.',
  },
};
const QUESTIONS = [
  { en: 'How long has this been happening?', ar: 'منذ متى بدأت الأعراض؟' },
  { en: 'How severe is it, and does it come and go?', ar: 'ما شدة الأعراض، وهل تأتي وتختفي أم مستمرة؟' },
  { en: 'Do you take any regular medication?', ar: 'هل تتناول أي أدوية بانتظام؟' },
  { en: 'Any known allergies or long-term conditions?', ar: 'هل لديك حساسية معروفة أو أمراض مزمنة؟' },
];

/** After an appointment request, the linked booking decides the status. Only a paid booking counts as confirmed. */
function stateOf(db: Db, c: ReviewCase): CaseState {
  if (!c.state.startsWith('appointment_')) return c.state;
  const a = db.appointments.find((x) => x.id === c.appointmentId);
  if (a?.status === 'Confirmed' || a?.status === 'Attended') return 'appointment_confirmed';
  if (a?.status === 'Held' && blocksSlot(a, new Date())) return 'appointment_pending';
  return 'appointment_required';
}

const patientView = (db: Db, c: ReviewCase): PatientCase => ({
  id: c.id, kind: c.kind, conversationId: c.conversationId, specialtyKey: c.specialtyKey, state: stateOf(db, c), createdAt: c.createdAt,
  isEmergency: c.urgency === 'emergency',
  ...(c.titleEn ? { titleEn: c.titleEn, titleAr: c.titleAr } : {}),
  // The review gate: the AI response when confirmed, only the doctor's text when edited, otherwise nothing.
  ...(releasedText(c) ? { releasedText: releasedText(c) } : {}),
});

/** The patient messages sent after a review. Fixed wording, in both languages. */
const REVIEWED: Record<ReviewAction, { kind: NotificationKind; en: string; ar: string }> = {
  confirm: {
    kind: 'conversation_reviewed',
    en: 'Your conversation has been reviewed by the doctor. The doctor has confirmed the information and guidance provided by NABD AI.',
    ar: 'راجع الطبيب محادثتك، وأكّد المعلومات والإرشادات التي قدّمها نبض AI.',
  },
  edit: {
    kind: 'conversation_reviewed',
    en: "Your conversation has been reviewed by the doctor. Please find the doctor's updated response below.",
    ar: 'راجع الطبيب محادثتك. ستجد رد الطبيب المُحدَّث بالأسفل.',
  },
  'request-appointment': {
    kind: 'appointment_requested',
    en: 'After reviewing your conversation, the doctor recommends scheduling an appointment to evaluate your condition. Please proceed to the appointment booking section to select a suitable date and time.',
    ar: 'بعد مراجعة محادثتك، يوصي الطبيب بحجز موعد لتقييم حالتك. انتقل إلى قسم حجز المواعيد لاختيار التاريخ والوقت المناسبين.',
  },
};

/** Sends a notification to the one user who owns this patient record. */
function notifyPatient(db: Db, patientId: string, n: { kind: NotificationKind; en: string; ar: string }, conversationId?: string): void {
  const user = db.users.find((u) => u.patientId === patientId);
  if (!user) return;
  db.notifications.push({ id: id(), userId: user.id, kind: n.kind, bodyEn: n.en, bodyAr: n.ar, conversationId, createdAt: now(), isRead: false });
}

const PHYSIO_ADDED = { kind: 'physio_updated' as const, en: 'Your therapist updated your exercises. Open Smart Physical Therapy to see them.', ar: 'حدّث أخصائي العلاج الطبيعي تمارينك. افتح العلاج الطبيعي الذكي لتراها.' };
const PHYSIO_REVIEWED = { kind: 'physio_updated' as const, en: 'Your therapist reviewed an exercise session. Open Smart Physical Therapy to see it.', ar: 'راجع أخصائي العلاج الطبيعي جلسة تمارين. افتح العلاج الطبيعي الذكي لتراها.' };

type CaseParts = Pick<ReviewCase, 'kind' | 'conversationId' | 'specialtyKey' | 'urgency' | 'summary' | 'draft' | 'messages' | 'attachments'> & Partial<Pick<ReviewCase, 'recommendations' | 'warningSigns'>>;

function newCase(db: Db, p: PatientRecord, parts: CaseParts): ReviewCase {
  const c: ReviewCase = {
    recommendations: [], warningSigns: [], ...parts,
    id: id(), patientId: p.id, patientNameEn: p.nameEn, patientNameAr: p.nameAr, state: 'pending_doctor_review', createdAt: now(), sources: [], rowVersion: '1', audit: [],
  };
  db.cases.push(c);
  return c;
}

/** The demo clinic until an admin saves its settings. */
export const DEMO_CLINIC: ClinicSettings = {
  slug: 'nabd', nameEn: 'NABD Medical Center', nameAr: 'مركز نبض الطبي', contactEmail: 'hello@nabd.health', contactPhone: '',
  primaryColor: '#0B8FAC', secondaryColor: '#7BC1B7', theme: 'light', language: 'ar',
};

const demoHours = (db: Db, d: Doctor): DoctorHours[] =>
  d.weekdays.map((day) => ({ id: `${d.id}-${day}`, branchId: db.branches[0]?.id ?? '', day, startTime: '09:00', endTime: '17:00', slotMinutes: 30 }));

const isBooked = (a: Appointment) => a.status === 'Confirmed' || a.status === 'Attended';

/** Development only: pretends there is, or is not, a physiotherapy booking. Null follows the real bookings. */
let physioDemo: boolean | null = null;

const isTherapist = (db: Db, d: Doctor) => db.specialties.some((s) => s.key === d.specialtyKey && s.module === 'physical_therapy');

const hasPhysioBooking = (db: Db, pid: string) =>
  physioDemo ?? db.appointments.some((a) => a.patientId === pid && isBooked(a) && isTherapist(db, find(db.doctors, a.doctorId)));

function requirePhysio(db: Db): string {
  const pid = patientId(db);
  if (!hasPhysioBooking(db, pid)) throw new ApiError(403, 'Book a physical therapy appointment first.');
  return pid;
}

/** A doctor may open a patient they have seen, are due to see, or have a case for in their specialty. */
const canOpenPatient = (db: Db, d: Doctor, pid: string) =>
  db.appointments.some((a) => a.doctorId === d.id && a.patientId === pid && isBooked(a)) ||
  db.cases.some((c) => c.patientId === pid && c.specialtyKey === d.specialtyKey) ||
  db.queue.some((q) => q.doctorId === d.id && q.patientId === pid) ||
  db.messages.some((m) => m.doctorId === d.id && m.patientId === pid) ||
  db.documents.some((x) => x.patientId === pid && x.specialtyKey === d.specialtyKey);

function openPatient(db: Db, pid: string): Doctor {
  const d = doctorOf(db);
  if (!canOpenPatient(db, d, pid)) throw new ApiError(403, 'You do not have access to this patient.');
  return d;
}

function requireTherapist(db: Db): Doctor {
  const d = doctorOf(db);
  if (!isTherapist(db, d)) throw new ApiError(403, 'You do not have access to this.');
  return d;
}

function checkSlot(db: Db, doctor: Doctor, startsAt: string): void {
  const slot = slotsFor(doctor, localDate(new Date(startsAt)), db.appointments, new Date()).find((s) => s.startsAt === startsAt);
  if (!slot?.available) throw new ApiError(409, 'This time is no longer available. Choose another one.');
}

function ownAppointment(db: Db, appointmentId: string): Appointment {
  const a = find(db.appointments, appointmentId);
  if (a.patientId !== patientId(db)) throw new ApiError(404, 'Not found.');
  return a;
}

function changeable(a: Appointment): Appointment {
  if (a.status !== 'Confirmed' || a.startsAt <= now()) throw new ApiError(409, 'This appointment can no longer be changed.');
  return a;
}


function patientConversation(db: Db, c: StoredConversation): Conversation {
  const kase = db.cases.find((x) => x.id === c.caseId);
  const status: ConversationStatus = kase ? stateOf(db, kase) : c.status;
  const released = kase ? releasedText(kase) : undefined;
  return {
    id: c.id, specialtyKey: c.specialtyKey, status, isEmergency: c.isEmergency, createdAt: c.createdAt, endedAt: c.endedAt,
    lastActivityAt: c.messages.at(-1)?.at ?? c.createdAt, title: c.messages.find((m) => m.role === 'patient' && m.text)?.text,
    responseForPatient: released, messages: c.messages.map(withUrls),
  };
}

function ownConversation(db: Db, conversationId: string): StoredConversation {
  const c = find(db.conversations, conversationId);
  if (c.patientId !== patientId(db)) throw new ApiError(404, 'Not found.');
  if (c.isEmergency) throw new ApiError(409, 'This chat stopped because of a possible emergency.');
  if (c.status !== 'in_progress') throw new ApiError(409, 'This conversation has ended. Start a new one.');
  return c;
}

function inRange(a: Appointment, from: string, to: string): boolean {
  const d = localDate(new Date(a.startsAt));
  return d >= from && d <= to;
}

export interface RegisterInput {
  name: string;
  email: string;
  password: string;
  gender: 'm' | 'f';
  dob: string;
}

export const mockApi = {
  isMock: true,
  subscribe,

  // ---- Auth ----
  me: (): Promise<User | null> => read((db) => { const u = currentUser(db); return u ? publicUser(u) : null; }),
  /** `remember` keeps the sign-in after the browser closes. */
  async login(email: string, password: string, remember = false): Promise<User> {
    const h = await hash(password);
    return read((db) => {
      const u = db.users.find((x) => x.email === email.trim().toLowerCase() && x.passwordHash === h);
      if (!u) throw new ApiError(401, 'Email or password is incorrect.');
      if (!u.verified) throw new ApiError(403, 'Confirm your email first.');
      sessionStorage.setItem(SESSION, u.id);
      if (remember) localStorage.setItem(SESSION, u.id);
      else localStorage.removeItem(SESSION);
      return publicUser(u);
    });
  },
  async register(input: RegisterInput): Promise<void> {
    const h = await hash(input.password);
    return write((db) => {
      const email = input.email.trim().toLowerCase();
      const existing = db.users.find((u) => u.email === email);
      if (existing?.verified) throw new ApiError(409, 'An account with this email already exists.');
      if (existing) { existing.passwordHash = h; return; }
      const pid = id();
      const name = input.name.trim();
      db.patients.push({ id: pid, nameEn: name, nameAr: name, email, phone: '', dob: input.dob, gender: input.gender, area: '', bloodType: '', allergies: [], chronic: [] });
      db.users.push({ id: id(), nameEn: name, nameAr: name, email, role: 'Patient', patientId: pid, passwordHash: h, verified: false });
    });
  },
  verifyOtp: (email: string, code: string): Promise<User> => write((db) => {
    const u = db.users.find((x) => x.email === email.trim().toLowerCase());
    if (!u || code !== MOCK_OTP) throw new ApiError(400, 'The code is incorrect or has expired.');
    u.verified = true;
    sessionStorage.setItem(SESSION, u.id);
    return publicUser(u);
  }),
  /** Same answer whether or not the email exists, so accounts cannot be discovered. The mock sends nothing. */
  sendOtp: (email: string): Promise<void> => read(() => { if (!email.trim()) throw new ApiError(400, 'Enter a valid email address'); }),
  async resetPassword(email: string, code: string, password: string): Promise<void> {
    const h = await hash(password);
    return write((db) => {
      const u = db.users.find((x) => x.email === email.trim().toLowerCase());
      if (!u || code !== MOCK_OTP) throw new ApiError(400, 'The code is incorrect or has expired.');
      u.passwordHash = h;
    });
  },
  async logout(): Promise<void> { sessionStorage.removeItem(SESSION); localStorage.removeItem(SESSION); },

  // ---- Catalogue ----
  specialties: (): Promise<Specialty[]> => read((db) => db.specialties),
  branches: (): Promise<Branch[]> => read((db) => db.branches),
  doctors: (): Promise<Doctor[]> => read((db) => db.doctors),
  /** Working days that still have a free time. */
  doctorDates: (doctorId: string): Promise<string[]> => read((db) => {
    const d = find(db.doctors, doctorId);
    const today = new Date();
    return workingDates(d, today).filter((date) => slotsFor(d, date, db.appointments, today).some((s) => s.available));
  }),
  slots: (doctorId: string, date: string): Promise<Slot[]> => read((db) => slotsFor(find(db.doctors, doctorId), date, db.appointments, new Date())),

  // ---- Appointments and payments ----
  myAppointments: (): Promise<Appointment[]> => read((db) => {
    const pid = patientId(db);
    return db.appointments.filter((a) => a.patientId === pid && a.status !== 'Held').sort((a, b) => a.startsAt.localeCompare(b.startsAt));
  }),
  /** `conversationId` links the booking to a doctor's appointment request. Paying for it confirms the request. */
  hold: (doctorId: string, branchId: string, startsAt: string, conversationId?: string): Promise<Appointment> => write((db) => {
    const p = find(db.patients, patientId(db));
    const d = find(db.doctors, doctorId);
    const s = db.specialties.find((x) => x.key === d.specialtyKey);
    if (!d.isActive || !find(db.branches, branchId).isActive || !s?.isActive || !s.isBookable) throw new ApiError(409, 'This doctor or branch is not available now.');
    const kase = conversationId ? db.cases.find((c) => (c.conversationId === conversationId || c.id === conversationId) && c.patientId === p.id) : undefined;
    if (conversationId) {
      if (!kase || !['appointment_required', 'appointment_pending'].includes(stateOf(db, kase))) throw new ApiError(409, 'This conversation does not need an appointment.');
      if (kase.specialtyKey !== d.specialtyKey) throw new ApiError(409, 'Choose a doctor in the same specialty.');
    }
    // Choosing a new time releases the patient's earlier unpaid hold.
    db.appointments = db.appointments.filter((a) => !(a.patientId === p.id && a.status === 'Held'));
    checkSlot(db, d, startsAt);
    const a: Appointment = {
      id: id(), patientId: p.id, patientNameEn: p.nameEn, patientNameAr: p.nameAr, doctorId, branchId, startsAt, status: 'Held', fee: d.fee,
      holdExpiresAt: new Date(Date.now() + HOLD_MINUTES * 60_000).toISOString(), conversationId,
    };
    db.appointments.push(a);
    if (kase) kase.appointmentId = a.id;
    return a;
  }),
  reschedule: (appointmentId: string, startsAt: string): Promise<Appointment> => write((db) => {
    const a = changeable(ownAppointment(db, appointmentId));
    checkSlot(db, find(db.doctors, a.doctorId), startsAt);
    a.startsAt = startsAt;
    return a;
  }),
  cancelAppointment: (appointmentId: string): Promise<Appointment> => write((db) => {
    const a = changeable(ownAppointment(db, appointmentId));
    a.status = 'Cancelled';
    return a;
  }),
  paymentMethods: (): Promise<PaymentMethod[]> => read(() => ['card', 'wallet', 'kiosk']),
  checkout: (appointmentId: string, method: PaymentMethod): Promise<Payment> => write((db) => {
    const a = ownAppointment(db, appointmentId);
    if (a.status !== 'Held' || !blocksSlot(a, new Date())) throw new ApiError(409, 'Your hold has expired. Choose a time again.');
    const pay: Payment = { id: id(), appointmentId, amount: a.fee, method, status: 'Pending' };
    db.payments.push(pay);
    return pay;
  }),
  payment: (paymentId: string): Promise<Payment & { appointment: Appointment }> => read((db) => {
    const p = find(db.payments, paymentId);
    return { ...p, appointment: ownAppointment(db, p.appointmentId) };
  }),
  /** Stands in for Paymob's signed webhook. Repeating it changes nothing. */
  simulateWebhook: (paymentId: string, success: boolean): Promise<Payment> => write((db) => {
    const p = find(db.payments, paymentId);
    if (p.status !== 'Pending') return p;
    const a = db.appointments.find((x) => x.id === p.appointmentId);
    if (success && a?.status === 'Held' && blocksSlot(a, new Date())) {
      p.status = 'Paid';
      a.status = 'Confirmed';
      delete a.holdExpiresAt;
    } else p.status = 'Failed';
    return p;
  }),

  // ---- Triage ----
  conversations: (): Promise<Conversation[]> => read((db) => {
    const pid = patientId(db);
    return db.conversations
      .filter((c) => c.patientId === pid)
      .map((c) => patientConversation(db, c))
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }),
  conversation: (conversationId: string): Promise<Conversation> => read((db) => {
    const c = find(db.conversations, conversationId);
    if (c.patientId !== patientId(db)) throw new ApiError(404, 'Not found.');
    return patientConversation(db, c);
  }),
  startConversation: (specialtyKey: string, lang: Lang): Promise<Conversation> => write((db) => {
    const p = find(db.patients, patientId(db));
    const s = db.specialties.find((x) => x.key === specialtyKey);
    if (!s?.isActive || !s.aiEnabled) throw new ApiError(400, 'AI triage is not available for this specialty.');
    const first = (lang === 'ar' ? p.nameAr : p.nameEn).split(' ')[0];
    const c: StoredConversation = {
      id: id(), patientId: p.id, specialtyKey, status: 'in_progress', isEmergency: false, isComplete: false, createdAt: now(),
      messages: [{ id: id(), role: 'assistant', kind: 'question', text: TEXT.hello[lang].replace('{name}', () => first), at: now() }],
    };
    db.conversations.push(c);
    return patientConversation(db, c);
  }),
  sendMessage: (conversationId: string, text: string, lang: Lang, attachment?: Attachment): Promise<Conversation> => write((db) => {
    const c = ownConversation(db, conversationId);
    const value = text.trim();
    if (!value && !attachment) throw new ApiError(400, 'Write a message first.');
    c.messages.push({ id: id(), role: 'patient', kind: 'message', text: value, at: now(), attachment });
    const reply = (kind: TriageMessage['kind'], message: string) => c.messages.push({ id: id(), role: 'assistant', kind, text: message, at: now() });

    if (isRedFlag(value)) {
      reply('emergency', TEXT.emergency[lang]);
      Object.assign(c, { status: 'pending_doctor_review', isEmergency: true, endedAt: now() });
      c.caseId = newCase(db, find(db.patients, c.patientId), {
        kind: 'Triage', conversationId: c.id, specialtyKey: c.specialtyKey, urgency: 'emergency', warningSigns: [value],
        summary: 'رصدت القواعد علامة خطر في رسالة المريض. راجع المحادثة فورًا.', draft: '',
        messages: clone(c.messages), attachments: c.messages.flatMap((m) => (m.attachment ? [m.attachment] : [])),
      }).id;
    } else if (attachment) {
      reply('notice', TEXT[attachment.kind === 'voice' ? 'voice' : 'file'][lang]);
    } else {
      const question = QUESTIONS[c.messages.filter((m) => m.role === 'patient' && m.text).length - 1];
      if (question) reply('question', question[lang]);
      else {
        c.isComplete = true;
        reply('notice', TEXT.enough[lang]);
      }
    }
    return patientConversation(db, c);
  }),
  submitConversation: (conversationId: string, lang: Lang): Promise<PatientCase> => write((db) => {
    const c = ownConversation(db, conversationId);
    const said = c.messages.filter((m) => m.role === 'patient');
    if (!said.length) throw new ApiError(400, 'Describe your symptoms first.');
    const lines = said.filter((m) => m.text).map((m) => `- ${m.text}`).join('\n');
    const draft = lang === 'ar'
      ? 'نموذج مسودة تجريبي: الأعراض التي ذكرتها تحتاج إلى مراجعة الطبيب. هذا تقييم مبدئي وليس تشخيصًا.'
      : 'Demo draft: the symptoms you described need a doctor’s assessment. This is a preliminary note, not a diagnosis.';
    const created = newCase(db, find(db.patients, c.patientId), {
      kind: 'Triage', conversationId: c.id, specialtyKey: c.specialtyKey, urgency: 'routine',
      summary: `ذكر المريض:\n${lines || '- لا يوجد نص، راجع المرفقات'}`,
      draft: lines ? draft : '',
      recommendations: lines ? [lang === 'ar' ? 'زيارة الطبيب إذا استمرت الأعراض أو زادت' : 'See a doctor if the symptoms continue or get worse'] : [],
      messages: clone(c.messages), attachments: said.flatMap((m) => (m.attachment ? [m.attachment] : [])),
    });
    Object.assign(c, { status: 'pending_doctor_review', endedAt: now(), caseId: created.id });
    return patientView(db, created);
  }),

  // ---- Cases ----
  myCases: (): Promise<PatientCase[]> => read((db) => {
    const pid = patientId(db);
    return db.cases.filter((c) => c.patientId === pid).sort((a, b) => b.createdAt.localeCompare(a.createdAt)).map((c) => patientView(db, c));
  }),
  uploadStudy: (specialtyKey: string, attachment: Attachment, note: string, kind: DocumentKind = 'lab'): Promise<PatientCase> => write((db) => {
    const p = find(db.patients, patientId(db));
    const s = db.specialties.find((x) => x.key === specialtyKey);
    if (!s?.isActive || !s.isBookable) throw new ApiError(400, 'Choose an available specialty.');
    db.documents.push({ id: id(), patientId: p.id, createdAt: now(), attachment, kind, specialtyKey, note: note.trim() || undefined });
    return patientView(db, newCase(db, p, {
      kind: 'Upload', specialtyKey, urgency: isRedFlag(note) ? 'emergency' : 'routine', draft: '', warningSigns: isRedFlag(note) ? [note.trim()] : [], attachments: [attachment], messages: [],
      summary: `ملف مرفوع للمراجعة: ${attachment.name}${note.trim() ? `\nملاحظة المريض: ${note.trim()}` : ''}\nلم يُجرَ أي تحليل آلي.`,
    }));
  }),
  reviewCases: (): Promise<ReviewCase[]> => read((db) => {
    const u = requireRole(db, 'Doctor', 'Admin');
    // Admins see emergencies in every specialty, so that they can chase unanswered ones.
    const visible = u.role === 'Admin' ? db.cases.filter((c) => c.urgency === 'emergency') : db.cases.filter((c) => c.specialtyKey === doctorOf(db).specialtyKey);
    return visible.map((c) => ({ ...c, state: stateOf(db, c) })).sort(byPriority).map((c) => ({ ...c, messages: c.messages.map(withUrls), attachments: c.attachments.map(withUrl) }));
  }),
  acknowledgeCase: (caseId: string): Promise<void> => write((db) => {
    const u = requireRole(db, 'Doctor', 'Admin');
    const c = find(db.cases, caseId);
    if (u.role === 'Doctor' && c.specialtyKey !== doctorOf(db).specialtyKey) throw new ApiError(404, 'Not found.');
    if (c.acknowledgedAt) return;
    c.acknowledgedAt = now();
    c.rowVersion = String(Number(c.rowVersion) + 1);
    c.audit.push({ at: now(), actorId: u.id, action: 'acknowledge' });
  }),
  /** One of the three review actions. Only a doctor of the case's specialty may act. */
  caseAction: (caseId: string, action: ReviewAction, rowVersion: string, text?: string): Promise<ReviewCase> => write((db) => {
    const d = doctorOf(db);
    const i = db.cases.findIndex((c) => c.id === caseId && c.specialtyKey === d.specialtyKey);
    if (i < 0) throw new ApiError(404, 'Not found.');
    const next = (db.cases[i] = applyCaseAction(db.cases[i], action, { doctorId: d.id, rowVersion, text, at: now() }));
    notifyPatient(db, next.patientId, REVIEWED[action], next.conversationId);
    return next;
  }),

  // ---- Notifications: each user sees only their own ----
  notifications: (): Promise<AppNotification[]> => read((db) => {
    const u = currentUser(db);
    if (!u) throw new ApiError(401, 'Sign in first.');
    return db.notifications.filter((n) => n.userId === u.id).sort((a, b) => b.createdAt.localeCompare(a.createdAt)).map((n): AppNotification => ({ id: n.id, kind: n.kind, bodyEn: n.bodyEn, bodyAr: n.bodyAr, conversationId: n.conversationId, appointmentId: n.appointmentId, createdAt: n.createdAt, isRead: n.isRead }));
  }),
  markNotificationRead: (notificationId: string): Promise<void> => write((db) => {
    const u = currentUser(db);
    const n = db.notifications.find((x) => x.id === notificationId && x.userId === u?.id);
    if (!n) throw new ApiError(404, 'Not found.');
    n.isRead = true;
  }),

  // ---- Records ----
  profile: (): Promise<PatientRecord> => read((db) => find(db.patients, patientId(db))),
  updateProfile: (changes: Partial<PatientRecord>): Promise<PatientRecord> => write((db) => {
    const u = requireRole(db, 'Patient');
    const p = find(db.patients, u.patientId!);
    const { nameEn, nameAr, phone, dob, area, bloodType, allergies, chronic, photo } = { ...p, ...changes };
    Object.assign(p, { nameEn, nameAr, phone, dob, area, bloodType, allergies, chronic, photo });
    Object.assign(u, { nameEn, nameAr });
    return p;
  }),
  visits: (pid?: string): Promise<Visit[]> => read((db) => {
    if (pid) openPatient(db, pid);
    const key = pid ?? patientId(db);
    return db.visits.filter((v) => v.patientId === key).sort((a, b) => b.date.localeCompare(a.date));
  }),
  documents: (pid?: string): Promise<PatientDocument[]> => read((db) => {
    if (pid) openPatient(db, pid);
    const key = pid ?? patientId(db);
    return db.documents.filter((d) => d.patientId === key).map((d) => ({ ...d, attachment: withUrl(d.attachment) })).reverse();
  }),
  addDocument: (attachment: Attachment, kind: DocumentKind = 'document'): Promise<void> => write((db) => {
    db.documents.push({ id: id(), patientId: patientId(db), createdAt: now(), attachment, kind });
  }),
  /** A doctor's comment on a file sent to their specialty. The patient is told, without the comment itself. */
  reviewDocument: (documentId: string, comment: string): Promise<void> => write((db) => {
    const d = doctorOf(db);
    const doc = db.documents.find((x) => x.id === documentId && x.specialtyKey === d.specialtyKey);
    if (!doc) throw new ApiError(404, 'Not found.');
    if (!comment.trim()) throw new ApiError(400, 'Write a comment for the patient.');
    Object.assign(doc, { doctorComment: comment.trim(), reviewedAt: now() });
    notifyPatient(db, doc.patientId, { kind: 'record_updated', en: 'A doctor commented on a file you uploaded. You can read it in your medical history.', ar: 'علّق طبيب على ملف رفعته. يمكنك قراءة التعليق في سجلك الطبي.' });
  }),
  patients: (): Promise<PatientRecord[]> => read((db) => {
    const d = doctorOf(db);
    return db.patients.filter((p) => canOpenPatient(db, d, p.id));
  }),
  patient: (pid: string): Promise<PatientRecord> => read((db) => { openPatient(db, pid); return find(db.patients, pid); }),
  prescribe: (v: Pick<Visit, 'patientId' | 'notes' | 'medications' | 'tests'> & { diagnosis: string }): Promise<Visit> => write((db) => {
    const d = openPatient(db, v.patientId);
    if (!v.medications.length && !v.tests.length) throw new ApiError(400, 'Add a medication or a test.');
    const visit: Visit = {
      id: id(), doctorId: d.id, patientId: v.patientId, date: localDate(new Date()), diagnosisEn: v.diagnosis, diagnosisAr: v.diagnosis,
      notes: v.notes, medications: v.medications, tests: v.tests,
    };
    db.visits.push(visit);
    return visit;
  }),

  // ---- Live queue ----
  myQueue: (): Promise<{ me: QueueEntry; ahead: number; serving?: number } | null> => read((db) => {
    const pid = patientId(db);
    const me = db.queue.find((q) => q.patientId === pid);
    if (!me) return null;
    const line = db.queue.filter((q) => q.doctorId === me.doctorId);
    return {
      me,
      ahead: line.filter((q) => q.number < me.number && q.status !== 'Done').length,
      serving: line.find((q) => q.status === 'InConsultation')?.number,
    };
  }),
  /** Gives the patient a number for today's visit. Checking in again returns the same ticket. */
  checkIn: (appointmentId: string): Promise<QueueEntry> => write((db) => {
    const a = ownAppointment(db, appointmentId);
    if (a.status !== 'Confirmed' || new Date(a.startsAt).toDateString() !== new Date().toDateString()) throw new ApiError(409, 'This appointment is not today.');
    const existing = db.queue.find((q) => q.appointmentId === a.id || (q.patientId === a.patientId && q.doctorId === a.doctorId));
    if (existing) return existing;
    const entry: QueueEntry = {
      id: id(), number: Math.max(0, ...db.queue.filter((q) => q.doctorId === a.doctorId).map((q) => q.number)) + 1, doctorId: a.doctorId,
      patientId: a.patientId, patientNameEn: a.patientNameEn, patientNameAr: a.patientNameAr, status: 'Waiting', appointmentId: a.id,
    };
    db.queue.push(entry);
    return entry;
  }),
  doctorQueue: (): Promise<QueueEntry[]> => read((db) => { const d = doctorOf(db); return db.queue.filter((q) => q.doctorId === d.id); }),
  callNext: (): Promise<void> => write((db) => {
    const d = doctorOf(db);
    const line = db.queue.filter((q) => q.doctorId === d.id);
    if (line.some((q) => q.status === 'InConsultation')) throw new ApiError(409, 'Finish the current consultation first.');
    const next = line.find((q) => q.status === 'Waiting');
    if (!next) throw new ApiError(409, 'No patients are waiting.');
    next.status = 'InConsultation';
  }),
  finishCurrent: (): Promise<void> => write((db) => {
    const d = doctorOf(db);
    const current = db.queue.find((q) => q.doctorId === d.id && q.status === 'InConsultation');
    if (current) current.status = 'Done';
  }),
  doctorAppointments: (): Promise<Appointment[]> => read((db) => {
    const d = doctorOf(db);
    return db.appointments.filter((a) => a.doctorId === d.id && a.status !== 'Held').sort((a, b) => a.startsAt.localeCompare(b.startsAt));
  }),

  // ---- Messages ----
  threads: (): Promise<MessageThread[]> => read((db) => {
    const u = requireRole(db, 'Patient', 'Doctor');
    const mine = (x: { patientId: string; doctorId: string }) => (u.role === 'Patient' ? x.patientId === u.patientId : x.doctorId === u.doctorId);
    const threads = new Map<string, MessageThread>();
    const open = (patient: string, doctor: string) => {
      const key = `${patient}|${doctor}`;
      const t = threads.get(key) ?? { patientId: patient, doctorId: doctor, messages: [] };
      threads.set(key, t);
      return t;
    };
    db.messages.filter(mine).forEach((m) => open(m.patientId, m.doctorId).messages.push(m.attachment ? { ...m, attachment: withUrl(m.attachment) } : m));
    // A patient can write to any doctor they have an appointment with.
    if (u.role === 'Patient') db.appointments.filter((a) => mine(a) && isBooked(a)).forEach((a) => open(a.patientId, a.doctorId));
    return [...threads.values()];
  }),
  sendDirect: (to: { patientId: string; doctorId: string }, text: string, attachment?: Attachment): Promise<DirectMessage> => write((db) => {
    const u = requireRole(db, 'Patient', 'Doctor');
    if (u.role === 'Patient') {
      const known = db.appointments.some((a) => a.patientId === u.patientId && a.doctorId === to.doctorId && isBooked(a))
        || db.messages.some((m) => m.patientId === u.patientId && m.doctorId === to.doctorId);
      if (to.patientId !== u.patientId || !known) throw new ApiError(403, 'You do not have access to this.');
    } else {
      if (to.doctorId !== u.doctorId) throw new ApiError(403, 'You do not have access to this.');
      openPatient(db, to.patientId);
    }
    if (!text.trim() && !attachment) throw new ApiError(400, 'Write a message first.');
    const m: DirectMessage = { id: id(), ...to, from: u.role === 'Patient' ? 'Patient' : 'Doctor', text: text.trim(), at: now(), attachment, status: 'sent' };
    db.messages.push(m);
    return m;
  }),
  /** Without ids, every message waiting for the signed-in user. Saves only when something changes, because each save calls the listeners again. */
  markDelivered: async (ids?: string[]): Promise<void> => {
    const waiting = (db: Db) => received(db).filter((m) => m.status === 'sent' && (!ids || ids.includes(m.id)));
    if ((await read(waiting)).length) await write((db) => waiting(db).forEach((m) => Object.assign(m, { status: 'delivered', deliveredAt: now() })));
  },
  markRead: (lastId: string): Promise<void> => write((db) => {
    const mine = received(db);
    const last = find(mine, lastId);
    mine.filter((m) => m.patientId === last.patientId && m.doctorId === last.doctorId && m.at <= last.at && m.status && m.status !== 'read')
      .forEach((m) => Object.assign(m, { status: 'read', deliveredAt: m.deliveredAt ?? now(), readAt: now() }));
  }),

  // ---- Articles ----
  articles: (): Promise<Article[]> => read((db) => [...db.articles].sort((a, b) => b.createdAt.localeCompare(a.createdAt))),
  saveArticle: (a: Omit<Article, 'id' | 'authorId' | 'createdAt'> & { id?: string }): Promise<Article> => write((db) => {
    const d = doctorOf(db);
    if (a.id) {
      const old = find(db.articles, a.id);
      if (old.authorId !== d.id) throw new ApiError(403, 'You can only change your own articles.');
      return Object.assign(old, a);
    }
    const created: Article = { ...a, id: id(), authorId: d.id, createdAt: now() };
    db.articles.push(created);
    return created;
  }),
  deleteArticle: (articleId: string): Promise<void> => write((db) => {
    if (find(db.articles, articleId).authorId !== doctorOf(db).id) throw new ApiError(403, 'You can only change your own articles.');
    db.articles = db.articles.filter((a) => a.id !== articleId);
  }),

  // ---- Physiotherapy ----
  setPhysioDemo: (v: boolean | null): void => { physioDemo = v; notify(); },
  hasPhysioAccess: (): Promise<boolean> => read((db) => hasPhysioBooking(db, patientId(db))),
  exercises: (): Promise<Exercise[]> => read((db) => db.exercises),
  myExercises: (): Promise<ExercisePrescription[]> => read((db) => {
    const pid = requirePhysio(db);
    return db.exercisePrescriptions.filter((e) => e.patientId === pid);
  }),
  mySessions: (): Promise<PhysioSession[]> => read((db) => {
    const pid = requirePhysio(db);
    return db.physioSessions.filter((s) => s.patientId === pid).reverse();
  }),
  logSession: (input: SessionInput): Promise<PhysioSession> => write((db) => {
    const pid = requirePhysio(db);
    const e = db.exercisePrescriptions.find((x) => x.id === input.prescriptionId && x.patientId === pid);
    if (!e) throw new ApiError(404, 'This exercise is not prescribed to you.');
    if (!(input.setsDone >= 1 && input.setsDone <= 50 && input.repsDone >= 0 && input.repsDone <= 5000)) throw new ApiError(400, 'Enter the sets and reps you did.');
    if (!(input.painLevel >= 0 && input.painLevel <= 10)) throw new ApiError(400, 'Pain must be from 0 to 10.');
    const s: PhysioSession = { id: id(), patientId: pid, prescriptionId: e.id, exerciseKey: e.exerciseKey, completedAt: now(), setsDone: input.setsDone, repsDone: input.repsDone, painLevel: input.painLevel };
    db.physioSessions.push(s);
    return s;
  }),
  therapistData: (): Promise<{ prescriptions: ExercisePrescription[]; sessions: PhysioSession[] }> => read((db) => {
    const d = requireTherapist(db);
    const prescriptions = db.exercisePrescriptions.filter((e) => e.doctorId === d.id);
    return { prescriptions, sessions: db.physioSessions.filter((s) => canOpenPatient(db, d, s.patientId)).reverse() };
  }),
  prescribeExercise: (pid: string, exerciseKey: string, sets: number, reps: number): Promise<ExercisePrescription> => write((db) => {
    const d = requireTherapist(db);
    openPatient(db, pid);
    if (!(sets >= 1 && sets <= 20 && reps >= 1 && reps <= 100)) throw new ApiError(400, 'Enter 1 to 20 sets and 1 to 100 reps.');
    // The same exercise prescribed again replaces the old one.
    db.exercisePrescriptions = db.exercisePrescriptions.filter((x) => !(x.patientId === pid && x.exerciseKey === exerciseKey));
    const e: ExercisePrescription = { id: id(), patientId: pid, doctorId: d.id, exerciseKey, sets, reps, createdAt: now() };
    db.exercisePrescriptions.push(e);
    notifyPatient(db, pid, PHYSIO_ADDED);
    return e;
  }),
  confirmSession: (sessionId: string, comment?: string): Promise<void> => write((db) => {
    requireTherapist(db);
    const s = find(db.physioSessions, sessionId);
    openPatient(db, s.patientId);
    if (s.confirmedAt) throw new ApiError(409, 'This session was already reviewed.');
    s.confirmedAt = now();
    s.doctorComment = comment?.trim() || undefined;
    notifyPatient(db, s.patientId, PHYSIO_REVIEWED);
  }),

  // ---- Admin ----
  adminAppointments: (from: string, to: string): Promise<Appointment[]> => read((db) => {
    requireRole(db, 'Admin');
    return db.appointments.filter((a) => a.status !== 'Held' && inRange(a, from, to)).sort((a, b) => b.startsAt.localeCompare(a.startsAt));
  }),
  stats: (from: string, to: string): Promise<DayStats[]> => read((db) => {
    requireRole(db, 'Admin');
    const days = new Map<string, DayStats>();
    for (const a of db.appointments) {
      if (a.status === 'Held' || !inRange(a, from, to)) continue;
      const date = localDate(new Date(a.startsAt));
      const s = days.get(date) ?? { date, total: 0, attended: 0, noShow: 0, cancelled: 0, revenue: 0 };
      s.total++;
      if (a.status === 'Attended') s.attended++;
      if (a.status === 'NoShow') s.noShow++;
      if (a.status === 'Cancelled') s.cancelled++;
      // Bookings are paid in advance, so only cancelled ones are counted as bringing in nothing.
      else s.revenue += a.fee;
      days.set(date, s);
    }
    return [...days.values()].sort((a, b) => a.date.localeCompare(b.date));
  }),
  updateSpecialty: (key: string, changes: Partial<Pick<Specialty, 'isActive' | 'aiEnabled' | 'nameAr' | 'nameEn'>>): Promise<Specialty> => write((db) => {
    requireRole(db, 'Admin');
    const s = db.specialties.find((x) => x.key === key);
    if (!s) throw new ApiError(404, 'Not found.');
    return Object.assign(s, changes);
  }),
  clinic: (): Promise<ClinicSettings> => read((db) => db.clinic ?? DEMO_CLINIC),
  saveClinic: (c: ClinicSettings): Promise<ClinicSettings> => write((db) => {
    requireRole(db, 'Admin');
    if (!/^#[0-9a-f]{6}$/i.test(c.primaryColor) || !/^#[0-9a-f]{6}$/i.test(c.secondaryColor)) throw new ApiError(400, 'Colours must look like #0B8FAC.');
    if (c.logoUrl && !c.logoUrl.startsWith('https://')) throw new ApiError(400, 'The logo must be an https link.');
    db.clinic = { ...c, slug: DEMO_CLINIC.slug, primaryColor: c.primaryColor.toUpperCase(), secondaryColor: c.secondaryColor.toUpperCase(), logoUrl: c.logoUrl || undefined };
    return db.clinic;
  }),
  saveSpecialty: (s: Specialty, isNew: boolean): Promise<Specialty> => write((db) => {
    requireRole(db, 'Admin');
    const old = db.specialties.find((x) => x.key === s.key);
    if (isNew && old) throw new ApiError(409, 'A specialty with this key already exists.');
    if (!isNew && !old) throw new ApiError(404, 'Not found.');
    if (old) return Object.assign(old, s);
    if (!/^[a-z][a-z0-9_-]*$/.test(s.key)) throw new ApiError(400, 'Use lowercase letters, digits, dashes and underscores, starting with a letter.');
    db.specialties.push({ ...s });
    return s;
  }),
  saveBranch: (b: Omit<Branch, 'id'> & { id?: string }): Promise<Branch> => write((db) => {
    requireRole(db, 'Admin');
    if (b.id) return Object.assign(find(db.branches, b.id), b);
    const created = { ...b, id: id() };
    db.branches.push(created);
    return created;
  }),
  adminDoctors: (): Promise<AdminDoctor[]> => read((db) => {
    requireRole(db, 'Admin');
    return db.doctors.map((d) => ({ ...d, specialtyKeys: [d.specialtyKey], hours: demoHours(db, d) }));
  }),
  saveDoctor: (d: DoctorInput & { id?: string }): Promise<Doctor> => write((db) => {
    requireRole(db, 'Admin');
    if (!d.specialtyKeys.length) throw new ApiError(400, 'Choose at least one specialty.');
    const fields = { nameEn: d.nameEn, nameAr: d.nameAr, titleEn: d.titleEn, titleAr: d.titleAr, bioEn: d.bioEn, bioAr: d.bioAr, years: d.years, fee: d.fee, isActive: d.isActive, specialtyKey: d.specialtyKeys[0] };
    if (d.id) return Object.assign(find(db.doctors, d.id), fields);
    // The demo has no email, so the new doctor cannot sign in here.
    const created: Doctor = { ...fields, id: id(), weekdays: [] };
    db.doctors.push(created);
    return created;
  }),
  /** The demo keeps working days only, at the first branch. */
  addHours: (doctorId: string, h: Omit<DoctorHours, 'id'>): Promise<void> => write((db) => {
    requireRole(db, 'Admin');
    const d = find(db.doctors, doctorId);
    d.weekdays = [...new Set([...d.weekdays, h.day])].sort();
  }),
  removeHours: (doctorId: string, hoursId: string): Promise<void> => write((db) => {
    requireRole(db, 'Admin');
    const d = find(db.doctors, doctorId);
    d.weekdays = d.weekdays.filter((day) => `${d.id}-${day}` !== hoursId);
  }),
  setBranchActive: (branchId: string, isActive: boolean): Promise<void> => write((db) => { requireRole(db, 'Admin'); find(db.branches, branchId).isActive = isActive; }),
  setDoctorActive: (doctorId: string, isActive: boolean): Promise<void> => write((db) => { requireRole(db, 'Admin'); find(db.doctors, doctorId).isActive = isActive; }),
  powerBiUrl: (): Promise<string> => read((db) => { requireRole(db, 'Admin'); return db.powerBiUrl; }),
  setPowerBiUrl: (url: string): Promise<void> => write((db) => {
    requireRole(db, 'Admin');
    if (url && !url.startsWith('https://app.powerbi.com/')) throw new ApiError(400, 'Use a link that starts with https://app.powerbi.com/');
    db.powerBiUrl = url;
  }),
};
