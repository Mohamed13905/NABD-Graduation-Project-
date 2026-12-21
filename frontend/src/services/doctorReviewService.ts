import { api } from '../api';
import { ApiError, type CaseState, type ReviewAction, type ReviewCase, type Urgency } from '../api/types';
import { fromServerMessages, type ServerMessage } from './aiChatService';
import { request, usesServer } from './http';

/** Every AI Review call the Doctor Workspace makes. The server shows a doctor only their own specialty's items. */
export interface DoctorReviewService {
  list(): Promise<ReviewCase[]>;
  get(id: string): Promise<ReviewCase>;
  /** Keeps the AI response as it is and releases it. Status becomes `confirmed`. */
  confirm(id: string, rowVersion: string): Promise<ReviewCase>;
  /** Releases only the doctor's text. The AI response stays unchanged for reference. Status becomes `edited`. */
  edit(id: string, rowVersion: string, response: string): Promise<ReviewCase>;
  /** Records the reason and asks the patient to book. Status becomes `appointment_required`. */
  requestAppointment(id: string, rowVersion: string, reason: string): Promise<ReviewCase>;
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

/** The server's names for the three decisions. */
const ACTIONS: Record<string, ReviewAction> = {
  confirm_ai_response: 'confirm',
  edit_ai_response: 'edit',
  request_patient_appointment: 'request-appointment',
};

export interface ServerReview {
  conversationId: string;
  patientId: string;
  patientNameEn: string;
  patientNameAr: string;
  specialtyKey: string;
  status: CaseState;
  urgency: Urgency;
  isEmergency: boolean;
  endedAt: string;
  hasAiSummary: boolean;
  summary?: string | null;
  assessment?: string | null;
  aiResponse?: string | null;
  recommendations: string[];
  warningSigns: string[];
  editedResponse?: string | null;
  decision?: { action: string; doctorId: string; at: string; reason?: string | null } | null;
  appointmentId?: string | null;
  acknowledgedAt?: string | null;
  rowVersion: string;
  messages: ServerMessage[];
  sources?: { fileName: string; excerpt: string }[];
}

export const fromServerReview = (r: ServerReview): ReviewCase => ({
  id: r.conversationId, kind: 'Triage', conversationId: r.conversationId, patientId: r.patientId, patientNameEn: r.patientNameEn, patientNameAr: r.patientNameAr,
  specialtyKey: r.specialtyKey, state: r.status, urgency: r.urgency, createdAt: r.endedAt, summary: r.summary ?? '',
  assessment: r.assessment ?? undefined, draft: r.aiResponse ?? '',
  recommendations: r.recommendations, warningSigns: r.warningSigns, editedResponse: r.editedResponse ?? undefined,
  decision: r.decision && ACTIONS[r.decision.action] ? { action: ACTIONS[r.decision.action], doctorId: r.decision.doctorId, at: r.decision.at, reason: r.decision.reason ?? undefined } : undefined,
  appointmentId: r.appointmentId ?? undefined, acknowledgedAt: r.acknowledgedAt ?? undefined, rowVersion: r.rowVersion,
  messages: fromServerMessages(r.messages), sources: (r.sources ?? []).map((s) => ({ specialty: r.specialtyKey, ...s })), attachments: [], audit: [],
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
