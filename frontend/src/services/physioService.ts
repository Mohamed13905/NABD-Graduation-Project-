import { api, type Exercise, type ExercisePrescription, type PhysioSession, type SessionInput } from '../api';
import { request, usesServer } from './http';

/**
 * Smart Physical Therapy. Patients need a confirmed or completed physical therapy visit; therapists a physical therapy specialty.
 * Camera tracking is not built yet, so sessions are logged by hand.
 */
export interface PhysioService {
  /** Whether the signed-in patient may open Smart Physical Therapy. */
  access(): Promise<boolean>;
  exercises(): Promise<Exercise[]>;
  myExercises(): Promise<ExercisePrescription[]>;
  mySessions(): Promise<PhysioSession[]>;
  log(input: SessionInput): Promise<PhysioSession>;
  /** The therapist's prescriptions and the sessions to review. */
  therapist(): Promise<{ prescriptions: ExercisePrescription[]; sessions: PhysioSession[] }>;
  prescribe(patientId: string, exerciseKey: string, sets: number, reps: number): Promise<ExercisePrescription>;
  confirm(sessionId: string, comment?: string): Promise<void>;
}

export const mockPhysio: PhysioService = {
  access: () => api.hasPhysioAccess(),
  exercises: () => api.exercises(),
  myExercises: () => api.myExercises(),
  mySessions: () => api.mySessions(),
  log: (input) => api.logSession(input),
  therapist: () => api.therapistData(),
  prescribe: (patientId, exerciseKey, sets, reps) => api.prescribeExercise(patientId, exerciseKey, sets, reps),
  confirm: (sessionId, comment) => api.confirmSession(sessionId, comment),
};

interface ServerExercise { key: string; nameEn: string; nameAr: string; instructionsEn: string; instructionsAr: string }
interface ServerPrescription { id: string; patientId: string; doctorId: string; exerciseKey: string; sets: number; reps: number; createdAt: string }
interface ServerSession {
  id: string; patientId: string; prescriptionId: string; exerciseKey: string; completedAt: string; setsDone: number; repsDone: number;
  painLevel: number; formScore?: number | null; confirmedAt?: string | null; doctorComment?: string | null;
}

const fromServerExercise = (e: ServerExercise): Exercise => ({
  key: e.key, nameEn: e.nameEn, nameAr: e.nameAr, instructionsEn: e.instructionsEn, instructionsAr: e.instructionsAr,
});

const fromServerPrescription = (e: ServerPrescription): ExercisePrescription => ({
  id: e.id, patientId: e.patientId, doctorId: e.doctorId, exerciseKey: e.exerciseKey, sets: e.sets, reps: e.reps, createdAt: e.createdAt,
});

export const fromServerSession = (s: ServerSession): PhysioSession => ({
  id: s.id, patientId: s.patientId, prescriptionId: s.prescriptionId, exerciseKey: s.exerciseKey, completedAt: s.completedAt,
  setsDone: s.setsDone, repsDone: s.repsDone, painLevel: s.painLevel, formScore: s.formScore ?? undefined,
  confirmedAt: s.confirmedAt ?? undefined, doctorComment: s.doctorComment ?? undefined,
});

export const httpPhysio: PhysioService = {
  // Asked each time, because a payment confirmed a moment ago can open it.
  access: async () => (await request<{ canUsePhysicalTherapy: boolean }>('/me')).canUsePhysicalTherapy,
  exercises: async () => (await request<ServerExercise[]>('/physio/exercises')).map(fromServerExercise),
  myExercises: async () => (await request<ServerPrescription[]>('/physio/prescriptions')).map(fromServerPrescription),
  mySessions: async () => (await request<ServerSession[]>('/physio/sessions')).map(fromServerSession),
  log: async (input) => fromServerSession(await request<ServerSession>('/physio/sessions', { method: 'POST', body: JSON.stringify({ ...input, engine: 'manual' }) })),
  therapist: async () => {
    const [prescriptions, sessions] = await Promise.all([
      request<ServerPrescription[]>('/physio/prescriptions'), request<ServerSession[]>('/physio/sessions'),
    ]);
    return { prescriptions: prescriptions.map(fromServerPrescription), sessions: sessions.map(fromServerSession) };
  },
  prescribe: async (patientId, exerciseKey, sets, reps) =>
    fromServerPrescription(await request<ServerPrescription>('/physio/prescriptions', { method: 'POST', body: JSON.stringify({ patientId, exerciseKey, sets, reps }) })),
  confirm: async (sessionId, comment) => {
    await request(`/physio/sessions/${sessionId}/confirm`, { method: 'POST', body: JSON.stringify({ comment: comment?.trim() || null }) });
  },
};

const pick = (): PhysioService => (usesServer() ? httpPhysio : mockPhysio);

export const physioService: PhysioService = {
  access: () => pick().access(),
  exercises: () => pick().exercises(),
  myExercises: () => pick().myExercises(),
  mySessions: () => pick().mySessions(),
  log: (input) => pick().log(input),
  therapist: () => pick().therapist(),
  prescribe: (patientId, exerciseKey, sets, reps) => pick().prescribe(patientId, exerciseKey, sets, reps),
  confirm: (sessionId, comment) => pick().confirm(sessionId, comment),
};
