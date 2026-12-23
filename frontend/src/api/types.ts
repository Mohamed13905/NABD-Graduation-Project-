// Shapes follow docs/contracts/api.md. The backend replaces the mock without changing these.

export type Role = 'Patient' | 'Doctor' | 'Admin';
export type Lang = 'ar' | 'en';
export type Urgency = 'routine' | 'urgent' | 'emergency';

export interface User {
  id: string;
  nameEn: string;
  nameAr: string;
  email: string;
  role: Role;
  patientId?: string;
  doctorId?: string;
  /** A doctor's specialties, from the server. */
  specialtyKeys?: string[];
  canUsePhysicalTherapy?: boolean;
}

/** Extra features a specialty turns on. Screens check this, never a specialty's name. */
export type SpecialtyModule = 'none' | 'physical_therapy';

export interface Specialty {
  key: string;
  nameEn: string;
  nameAr: string;
  descriptionEn: string;
  descriptionAr: string;
  icon: string;
  module: SpecialtyModule;
  isActive: boolean;
  isBookable: boolean;
  aiEnabled: boolean;
}

export type ThemeMode = 'light' | 'dark';

/** The clinic's name, contact details and branding. Anyone may read it; admins change it. */
export interface ClinicSettings {
  slug: string;
  nameEn: string;
  nameAr: string;
  contactEmail: string;
  contactPhone: string;
  /** An https address, or none for the NABD mark. */
  logoUrl?: string;
  /** Like #0B8FAC. */
  primaryColor: string;
  secondaryColor: string;
  /** What visitors see until they choose for themselves. */
  theme: ThemeMode;
  language: Lang;
}

/** A specialty as admins see it, with the AI collection it searches. */
export interface AdminSpecialty extends Specialty { qdrantCollectionName?: string }

/** Weekly working hours at one branch. Times are in the clinic's time zone. */
export interface DoctorHours { id: string; branchId: string; day: number; startTime: string; endTime: string; slotMinutes: number }

/** What an admin fills in for a doctor. */
export interface DoctorInput {
  nameEn: string; nameAr: string; titleEn: string; titleAr: string; bioEn: string; bioAr: string;
  years: number; fee: number; specialtyKeys: string[]; isActive: boolean;
}

export interface AdminDoctor extends Doctor { specialtyKeys: string[]; hours: DoctorHours[] }

export interface Branch {
  id: string;
  nameEn: string;
  nameAr: string;
  addressEn: string;
  addressAr: string;
  phone: string;
  isActive: boolean;
}

export interface Doctor {
  id: string;
  nameEn: string;
  nameAr: string;
  titleEn: string;
  titleAr: string;
  bioEn: string;
  bioAr: string;
  specialtyKey: string;
  fee: number;
  years: number;
  /** 0 = Sunday ... 6 = Saturday */
  weekdays: number[];
  isActive: boolean;
}

export interface Slot {
  startsAt: string;
  available: boolean;
  /** The branch of this time, from the server. */
  branchId?: string;
}

export type AppointmentStatus = 'Held' | 'Confirmed' | 'Cancelled' | 'Attended' | 'NoShow';

export interface Appointment {
  id: string;
  patientId: string;
  patientNameEn: string;
  patientNameAr: string;
  doctorId: string;
  branchId: string;
  startsAt: string;
  status: AppointmentStatus;
  fee: number;
  holdExpiresAt?: string;
  /** Set when the booking answers a doctor's appointment request. */
  conversationId?: string;
  noteEn?: string;
  noteAr?: string;
}

export type PaymentMethod = 'card' | 'wallet' | 'kiosk';

export interface Payment {
  id: string;
  appointmentId: string;
  amount: number;
  method: PaymentMethod;
  /** Refund: paid after the hold ended, so the visit is not confirmed and the clinic returns the money. */
  status: 'Pending' | 'Paid' | 'Failed' | 'Refund';
}

export interface Attachment {
  id: string;
  name: string;
  kind: 'image' | 'voice' | 'video' | 'file';
  url?: string;
  durationSec?: number;
}

export interface TriageMessage {
  id: string;
  role: 'patient' | 'assistant';
  kind: 'message' | 'question' | 'emergency' | 'notice';
  text: string;
  at: string;
  attachment?: Attachment;
}

/** The server's conversation statuses, in the order a conversation moves through them. */
export type ConversationStatus =
  | 'in_progress'
  | 'pending_doctor_review'
  | 'confirmed'
  | 'edited'
  | 'appointment_required'
  | 'appointment_pending'
  | 'appointment_confirmed';

/** One AI chat. Its specialty is fixed when it starts and never changes. */
export interface ConversationSummary {
  id: string;
  specialtyKey: string;
  status: ConversationStatus;
  /** Warning signs were found. The chat has stopped and doctors were alerted. */
  isEmergency: boolean;
  createdAt: string;
  lastActivityAt: string;
  endedAt?: string;
  /** First thing the patient wrote, when known. */
  title?: string;
}

export interface Conversation extends ConversationSummary {
  messages: TriageMessage[];
  /** Empty until a doctor decides. Never the AI's own draft. */
  responseForPatient?: string;
}

/** How the demo data stores a conversation. */
export interface StoredConversation extends Omit<Conversation, 'title' | 'responseForPatient' | 'lastActivityAt'> {
  patientId: string;
  isComplete: boolean;
  caseId?: string;
}

/** A review item's status: the conversation's status once the patient has ended it. */
export type CaseState = Exclude<ConversationStatus, 'in_progress'>;

/** The doctor's three review actions. */
export type ReviewAction = 'confirm' | 'edit' | 'request-appointment';

export interface ReviewDecision {
  action: ReviewAction;
  doctorId: string;
  at: string;
  /** Why the doctor wants to see the patient. Staff only. */
  reason?: string;
}

/** One extracted lab value. `missing` means it could not be read, and it is never guessed. */
export interface LabValue {
  test: string;
  value: string;
  ref: string;
  flag: 'high' | 'normal' | 'missing';
}

export interface AuditEntry {
  at: string;
  actorId: string;
  action: string;
}

/** Doctor-only view. Never returned to patients. */
export interface ReviewCase {
  id: string;
  kind: 'Triage' | 'Upload';
  titleEn?: string;
  titleAr?: string;
  labs?: LabValue[];
  conversationId?: string;
  patientId: string;
  patientNameEn: string;
  patientNameAr: string;
  specialtyKey: string;
  state: CaseState;
  urgency: Urgency;
  createdAt: string;
  /** AI-generated summary for the doctor. */
  summary: string;
  /** The AI's preliminary assessment, for the doctor. The demo data has none and shows the draft instead. */
  assessment?: string;
  /** The original AI response for the patient. Never changed, and never sent once edited. */
  draft: string;
  /** AI recommendations, shown to the doctor only. */
  recommendations: string[];
  /** Warning signs or risk indicators found by the rules or the AI. */
  warningSigns: string[];
  sources: { specialty: string; fileName: string; excerpt: string }[];
  messages: TriageMessage[];
  attachments: Attachment[];
  /** The doctor's own text. Kept apart from the AI response. */
  editedResponse?: string;
  decision?: ReviewDecision;
  /** Booking made from an appointment request. */
  appointmentId?: string;
  acknowledgedAt?: string;
  /** Sent back with each action. A changed value means another doctor acted first. */
  rowVersion: string;
  audit: AuditEntry[];
}

export interface PatientCase {
  id: string;
  kind: ReviewCase['kind'];
  conversationId?: string;
  specialtyKey: string;
  state: CaseState;
  createdAt: string;
  isEmergency: boolean;
  titleEn?: string;
  titleAr?: string;
  /** What the doctor released: the AI response when confirmed, the doctor's text when edited. Nothing else. */
  releasedText?: string;
}

export type NotificationKind = 'conversation_reviewed' | 'appointment_requested' | 'appointment_updated' | 'payment_updated' | 'emergency_alert' | 'direct_message' | 'record_updated' | 'physio_updated';

/** A message for exactly one user. */
export interface AppNotification {
  id: string;
  kind: NotificationKind;
  bodyEn: string;
  bodyAr: string;
  conversationId?: string;
  appointmentId?: string;
  createdAt: string;
  isRead: boolean;
}

export interface PatientRecord {
  id: string;
  nameEn: string;
  nameAr: string;
  email: string;
  phone: string;
  dob: string;
  gender: 'm' | 'f';
  area: string;
  bloodType: string;
  allergies: string[];
  chronic: string[];
  photo?: string;
  insurance?: { providerEn: string; providerAr: string; policyNumber: string; coveragePercent: number; validUntil: string };
}

export interface Medication {
  name: string;
  dosage: string;
  frequency: string;
  duration: string;
  instructions: string;
}

export interface OrderedTest {
  name: string;
  kind: 'lab' | 'radiology';
}

export interface Visit {
  id: string;
  patientId: string;
  doctorId: string;
  date: string;
  diagnosisEn: string;
  diagnosisAr: string;
  notes: string;
  medications: Medication[];
  tests: OrderedTest[];
  /** From the server. The demo data finds it from the doctor. */
  specialtyKey?: string;
}

export type DocumentKind = 'lab' | 'radiology' | 'document';

/** An uploaded file. With a specialty, that specialty's doctors may open it and comment. */
export interface PatientDocument {
  id: string;
  patientId: string;
  createdAt: string;
  attachment: Attachment;
  kind?: DocumentKind;
  specialtyKey?: string;
  note?: string;
  doctorComment?: string;
  reviewedAt?: string;
}

/** A patient as a doctor's list shows them. */
export interface PatientSummary {
  id: string;
  nameEn: string;
  nameAr: string;
  dob: string;
}

export interface QueueEntry {
  id: string;
  number: number;
  doctorId: string;
  patientId?: string;
  patientNameEn: string;
  patientNameAr: string;
  status: 'Waiting' | 'InConsultation' | 'Done' | 'Skipped';
  /** The visit this ticket is for. */
  appointmentId?: string;
}

/** Delivered means the other person's browser has it. Read means they saw it. */
export type MessageStatus = 'sent' | 'delivered' | 'read';

export interface DirectMessage {
  id: string;
  patientId: string;
  doctorId: string;
  from: 'Patient' | 'Doctor';
  text: string;
  at: string;
  attachment?: Attachment;
  /** Missing on demo messages from before receipts, which count as read. */
  status?: MessageStatus;
  deliveredAt?: string;
  readAt?: string;
}

export interface MessageThread {
  patientId: string;
  doctorId: string;
  messages: DirectMessage[];
}

/** A conversation without its messages. Names come from the server; the demo looks them up instead. */
export interface ThreadInfo {
  patientId: string;
  doctorId: string;
  patientNameEn?: string;
  patientNameAr?: string;
  doctorNameEn?: string;
  doctorNameAr?: string;
  lastMessageAt?: string;
  /** The latest message, for the preview in the list. The server shortens its text. */
  lastMessage?: Pick<DirectMessage, 'from' | 'text' | 'attachment'>;
  unread: number;
}

export interface Article {
  id: string;
  titleEn: string;
  titleAr: string;
  bodyEn: string;
  bodyAr: string;
  /** null = general preventive care */
  specialtyKey: string | null;
  authorId: string;
  createdAt: string;
  excerptEn?: string;
  excerptAr?: string;
  cover?: string;
}

export interface Exercise {
  key: string;
  nameEn: string;
  nameAr: string;
  instructionsEn?: string;
  instructionsAr?: string;
}

export interface ExercisePrescription {
  id: string;
  patientId: string;
  doctorId: string;
  exerciseKey: string;
  sets: number;
  reps: number;
  createdAt?: string;
}

export interface PhysioSession {
  id: string;
  patientId: string;
  prescriptionId?: string;
  exerciseKey: string;
  completedAt: string;
  setsDone?: number;
  repsDone?: number;
  /** From 0, no pain, to 10. */
  painLevel?: number;
  /** Share of camera-tracked reps done correctly. Empty for sessions the patient typed in. */
  formScore?: number;
  confirmedAt?: string;
  doctorComment?: string;
}

/** What the patient reports after doing an exercise. */
export interface SessionInput {
  prescriptionId: string;
  setsDone: number;
  repsDone: number;
  painLevel: number;
}

export interface DayStats {
  date: string;
  total: number;
  attended: number;
  noShow: number;
  cancelled: number;
  revenue: number;
}

export class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
    /** The server's error code, such as token.already_rotated. */
    public code?: string,
  ) {
    super(message);
  }
}
