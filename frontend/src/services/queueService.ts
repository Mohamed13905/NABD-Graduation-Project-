import { api, type QueueEntry } from '../api';
import { request, usesServer } from './http';

/** The patient's own place: how many are ahead and who is being seen. Nothing about the others. */
export interface MyTicket { me: QueueEntry; ahead: number; serving?: number }

export interface QueueService {
  /** Today's ticket of the signed-in patient, or nothing before check-in. */
  mine(): Promise<MyTicket | null>;
  /** Gives a number for a visit today. Patients can check in from one hour before. Again returns the same ticket. */
  checkIn(appointmentId: string): Promise<void>;
  /** Today's line of the signed-in doctor. */
  doctorQueue(): Promise<QueueEntry[]>;
  callNext(): Promise<void>;
  /** Finishes the consultation in progress, which also completes the visit. */
  finishCurrent(): Promise<void>;
}

const mockQueue: QueueService = {
  mine: () => api.myQueue(),
  checkIn: async (id) => { await api.checkIn(id); },
  doctorQueue: () => api.doctorQueue(),
  callNext: () => api.callNext(),
  finishCurrent: () => api.finishCurrent(),
};

// ---- The backend: /queue. See docs/contracts/api.md ----

type ServerQueueStatus = 'waiting' | 'in_consultation' | 'done' | 'skipped';
const STATUS: Record<ServerQueueStatus, QueueEntry['status']> = { waiting: 'Waiting', in_consultation: 'InConsultation', done: 'Done', skipped: 'Skipped' };

interface ServerTicket {
  id: string; number: number; status: ServerQueueStatus; ahead: number; servingNumber?: number | null;
  appointmentId: string; doctorId: string; doctorNameEn: string; doctorNameAr: string;
}
interface ServerEntry {
  id: string; number: number; status: ServerQueueStatus; appointmentId: string; patientId: string; patientNameEn: string; patientNameAr: string;
}

/** With more than one visit today, the one still open comes first. */
export function fromServerTickets(list: ServerTicket[]): MyTicket | null {
  const t = list.find((x) => x.status === 'waiting' || x.status === 'in_consultation') ?? list.at(-1);
  if (!t) return null;
  return {
    me: { id: t.id, number: t.number, doctorId: t.doctorId, patientNameEn: '', patientNameAr: '', status: STATUS[t.status], appointmentId: t.appointmentId },
    ahead: t.ahead, serving: t.servingNumber ?? undefined,
  };
}

export const fromServerEntry = (e: ServerEntry): QueueEntry => ({
  id: e.id, number: e.number, doctorId: '', patientId: e.patientId, patientNameEn: e.patientNameEn, patientNameAr: e.patientNameAr,
  status: STATUS[e.status], appointmentId: e.appointmentId,
});

const post = (path: string, body: object = {}) => request<void>(path, { method: 'POST', body: JSON.stringify(body) });

const httpQueue: QueueService = {
  mine: async () => fromServerTickets(await request<ServerTicket[]>('/queue/mine')),
  checkIn: async (appointmentId) => { await request<string>('/queue/check-in', { method: 'POST', body: JSON.stringify({ appointmentId }) }); },
  doctorQueue: async () => (await request<ServerEntry[]>('/queue')).map(fromServerEntry),
  // A doctor's own line. The server ignores the doctor for doctors.
  callNext: () => post('/queue/next', { doctorId: null }),
  finishCurrent: async () => {
    const current = (await request<ServerEntry[]>('/queue')).find((e) => e.status === 'in_consultation');
    if (current) await post(`/queue/${current.id}/finish`);
  },
};

const pick = () => (usesServer() ? httpQueue : mockQueue);

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const queueService: QueueService = {
  mine: () => pick().mine(),
  checkIn: (id) => pick().checkIn(id),
  doctorQueue: () => pick().doctorQueue(),
  callNext: () => pick().callNext(),
  finishCurrent: () => pick().finishCurrent(),
};

export { httpQueue };
