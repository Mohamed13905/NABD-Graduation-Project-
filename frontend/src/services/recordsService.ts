import { api, toAttachment, type Attachment, type DocumentKind, type Medication, type OrderedTest, type PatientDocument, type PatientRecord, type PatientSummary, type Visit } from '../api';
import { localDate } from '../api/mock/slots';
import { fromServerPatient, type ServerPatient } from './catalogueService';
import { request, settings, usesServer } from './http';

export interface Upload {
  kind: DocumentKind;
  /** The specialty asked to look at it. Without one, only the patient sees the file. */
  specialtyKey?: string;
  note?: string;
}

export interface NewPrescription {
  patientId: string;
  diagnosis: string;
  notes: string;
  medications: Medication[];
  tests: OrderedTest[];
}

/** Prescriptions, uploaded files and patients. Patients get their own; doctors name a patient they may see. */
export interface RecordsService {
  visits(patientId?: string): Promise<Visit[]>;
  prescribe(p: NewPrescription): Promise<Visit>;
  documents(patientId?: string): Promise<PatientDocument[]>;
  upload(file: File, u: Upload): Promise<void>;
  review(documentId: string, comment: string): Promise<void>;
  patients(): Promise<PatientSummary[]>;
  patient(id: string): Promise<PatientRecord>;
}

const summary = (p: PatientRecord): PatientSummary => ({ id: p.id, nameEn: p.nameEn, nameAr: p.nameAr, dob: p.dob });

export const mockRecords: RecordsService = {
  visits: (patientId) => api.visits(patientId),
  prescribe: (p) => api.prescribe(p),
  documents: (patientId) => api.documents(patientId),
  upload: async (file, u) => {
    const a = toAttachment(file);
    if (u.specialtyKey) await api.uploadStudy(u.specialtyKey, a, u.note ?? '', u.kind);
    else await api.addDocument(a, u.kind);
  },
  review: (documentId, comment) => api.reviewDocument(documentId, comment),
  patients: async () => (await api.patients()).map(summary),
  patient: (id) => api.patient(id),
};

interface ServerPrescription {
  id: string; patientId: string; doctorId: string; specialtyKey: string; issuedAt: string; diagnosis: string; notes?: string | null;
  medications: { name: string; dosage: string; frequency: string; duration?: string | null; instructions?: string | null }[];
  tests: OrderedTest[];
}

interface ServerDocument {
  id: string; patientId: string; fileName: string; contentType: string; kind: DocumentKind | 'chat_attachment'; specialtyKey?: string | null;
  patientNote?: string | null; doctorComment?: string | null; reviewedAt?: string | null; createdAt: string;
}

/** One prescription is one visit in the app. Its date is the day it was issued, where the user is. */
export const fromServerPrescription = (p: ServerPrescription): Visit => ({
  id: p.id, patientId: p.patientId, doctorId: p.doctorId, specialtyKey: p.specialtyKey, date: localDate(new Date(p.issuedAt)),
  diagnosisEn: p.diagnosis, diagnosisAr: p.diagnosis, notes: p.notes ?? '',
  medications: p.medications.map((m) => ({ name: m.name, dosage: m.dosage, frequency: m.frequency, duration: m.duration ?? '', instructions: m.instructions ?? '' })),
  tests: p.tests,
});

/** Files are fetched with the token when shown, from /files. */
export const fromServerDocument = (d: ServerDocument): PatientDocument => {
  const attachment: Attachment = { id: d.id, name: d.fileName, kind: d.contentType.startsWith('image/') ? 'image' : 'file', url: `${settings.baseUrl}/files/${d.id}` };
  return {
    id: d.id, patientId: d.patientId, createdAt: d.createdAt, attachment, kind: d.kind === 'chat_attachment' ? 'document' : d.kind,
    specialtyKey: d.specialtyKey ?? undefined, note: d.patientNote ?? undefined, doctorComment: d.doctorComment ?? undefined, reviewedAt: d.reviewedAt ?? undefined,
  };
};

const forPatient = (patientId?: string) => (patientId ? `?patientId=${encodeURIComponent(patientId)}` : '');

export const httpRecords: RecordsService = {
  visits: async (patientId) => (await request<ServerPrescription[]>(`/prescriptions${forPatient(patientId)}`)).map(fromServerPrescription),
  prescribe: async (p) => fromServerPrescription(await request<ServerPrescription>('/prescriptions', {
    method: 'POST',
    body: JSON.stringify({ patientId: p.patientId, diagnosis: p.diagnosis, notes: p.notes || null, medications: p.medications, tests: p.tests }),
  })),
  documents: async (patientId) => (await request<ServerDocument[]>(`/documents${forPatient(patientId)}`)).map(fromServerDocument),
  upload: async (file, u) => {
    const form = new FormData();
    form.append('file', file, file.name);
    form.append('kind', u.kind);
    if (u.specialtyKey) form.append('specialtyKey', u.specialtyKey);
    if (u.note?.trim()) form.append('note', u.note.trim());
    await request('/documents', { method: 'POST', body: form });
  },
  review: async (documentId, comment) => { await request(`/documents/${documentId}/review`, { method: 'POST', body: JSON.stringify({ comment }) }); },
  // The server pages its list. The first 50, by name, are enough for one doctor's screen.
  patients: async () => (await request<{ items: { id: string; nameEn: string; nameAr: string; dateOfBirth: string }[] }>('/patients')).items
    .map((p) => ({ id: p.id, nameEn: p.nameEn, nameAr: p.nameAr, dob: p.dateOfBirth })),
  patient: async (id) => fromServerPatient(await request<ServerPatient>(`/patients/${id}`), ''),
};

const pick = (): RecordsService => (usesServer() ? httpRecords : mockRecords);

export const recordsService: RecordsService = {
  visits: (patientId) => pick().visits(patientId),
  prescribe: (p) => pick().prescribe(p),
  documents: (patientId) => pick().documents(patientId),
  upload: (file, u) => pick().upload(file, u),
  review: (documentId, comment) => pick().review(documentId, comment),
  patients: () => pick().patients(),
  patient: (id) => pick().patient(id),
};
