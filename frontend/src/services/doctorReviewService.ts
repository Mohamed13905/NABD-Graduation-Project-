import { api } from '../api';
import { ApiError, type CaseState, type ReviewCase, type ReviewDecision, type Urgency } from '../api/types';
import { fromServerMessages, type ServerMessage } from './aiChatService';
import { request, usesServer } from './http';

/** Every AI Review call the Doctor Workspace makes. The server shows a doctor only their own specialty's items. */
export interface DoctorReviewService {
  list(): Promise<ReviewCase[]>;
  get(id: string): Promise<ReviewCase>;
  /** Keeps the AI response as it is and releases it. Status becomes `confirmed`. */
  confirm(id: string, rowVersion: number): Promise<ReviewCase>;
  /** Releases only the doctor's text. The AI response stays unchanged for reference. Status becomes `edited`. */
  edit(id: string, rowVersion: number, response: string): Promise<ReviewCase>;
  /** Records the reason and asks the patient to book. Status becomes `appointment_required`. */
  requestAppointment(id: string, rowVersion: number, reason: string): Promise<ReviewCase>;
}

export const mockReviews: DoctorReviewService = {
  list: () => api.reviewCases(),
  get: async (id) => {
    const c = (await api.reviewCases()).find((x) => x.id === id);
    if (!c) throw new ApiError(404, 'Not found.');
    return c;
  },
  confirm: (id, v) => api.caseAction(id, 'confirm', v),
  edit: (id, v, text) => api.caseAction(id, 'edit', v, text),
  requestAppointment: (id, v, reason) => api.caseAction(id, 'request-appointment', v, reason),
};

// ---- The backend: GET /reviews and the three actions, keyed by conversation. See docs/contracts/api.md ----

export interface ServerReview {
  conversationId: string;
  patientId: string;
  patientNameEn: string;
  patientNameAr: string;
  specialtyKey: string;
  status: CaseState;
  urgency: Urgency;
  createdAt: string;
  summary: string;
  assessment: string;
  recommendations: string[];
  warningSigns: string[];
  editedResponse?: string | null;
  decision?: (Omit<ReviewDecision, 'action'> & { action: 'confirm' | 'edit' | 'request_appointment' }) | null;
  appointmentId?: string | null;
  acknowledgedAt?: string | null;
  rowVersion: number;
  messages: ServerMessage[];
  sources?: { specialty: string; fileName: string; excerpt: string }[];
}

export const fromServerReview = (r: ServerReview): ReviewCase => ({
  id: r.conversationId, kind: 'Triage', conversationId: r.conversationId, patientId: r.patientId, patientNameEn: r.patientNameEn, patientNameAr: r.patientNameAr,
  specialtyKey: r.specialtyKey, state: r.status, urgency: r.urgency, createdAt: r.createdAt, summary: r.summary, draft: r.assessment,
  recommendations: r.recommendations, warningSigns: r.warningSigns, editedResponse: r.editedResponse ?? undefined,
  decision: r.decision ? { ...r.decision, action: r.decision.action === 'request_appointment' ? 'request-appointment' : r.decision.action } : undefined,
  appointmentId: r.appointmentId ?? undefined, acknowledgedAt: r.acknowledgedAt ?? undefined, rowVersion: r.rowVersion,
  messages: fromServerMessages(r.messages), sources: r.sources ?? [], attachments: [], audit: [],
});

const act = async (id: string, action: string, body: object) =>
  fromServerReview(await request<ServerReview>(`/reviews/${id}/${action}`, { method: 'POST', body: JSON.stringify(body) }));

export const httpReviews: DoctorReviewService = {
  list: async () => (await request<ServerReview[]>('/reviews')).map(fromServerReview),
  get: async (id) => fromServerReview(await request<ServerReview>(`/reviews/${id}`)),
  confirm: (id, rowVersion) => act(id, 'confirm', { rowVersion }),
  edit: (id, rowVersion, response) => act(id, 'edit', { rowVersion, response }),
  requestAppointment: (id, rowVersion, reason) => act(id, 'request-appointment', { rowVersion, reason }),
};

const pickService = () => (usesServer() ? httpReviews : mockReviews);

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const doctorReviewService: DoctorReviewService = {
  list: () => pickService().list(),
  get: (id) => pickService().get(id),
  confirm: (id, v) => pickService().confirm(id, v),
  edit: (id, v, text) => pickService().edit(id, v, text),
  requestAppointment: (id, v, reason) => pickService().requestAppointment(id, v, reason),
};
