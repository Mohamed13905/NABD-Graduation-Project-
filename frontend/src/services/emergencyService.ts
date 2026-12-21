import { api } from '../api';
import type { ConversationStatus } from '../api/types';
import { request, usesServer } from './http';

/** An emergency found in a chat. Staff see who and when; medical details stay in the doctor's AI Review. */
export interface Emergency {
  conversationId: string;
  specialtyKey: string;
  patientNameEn: string;
  patientNameAr: string;
  raisedAt: string;
  /** Set when nobody answered in time and the admins were alerted again. */
  escalatedAt?: string;
  acknowledgedAt?: string;
  /** Only the demo data has it. */
  status?: ConversationStatus;
}

/** Unanswered first. Doctors get their own specialties, admins every specialty. */
export interface EmergencyService {
  list(): Promise<Emergency[]>;
  /** Says that someone is responding. It changes nothing for the patient. */
  acknowledge(conversationId: string): Promise<void>;
}

export const mockEmergencies: EmergencyService = {
  list: async () => (await api.reviewCases()).filter((c) => c.urgency === 'emergency').map((c) => ({
    conversationId: c.id, specialtyKey: c.specialtyKey, patientNameEn: c.patientNameEn, patientNameAr: c.patientNameAr,
    raisedAt: c.createdAt, acknowledgedAt: c.acknowledgedAt, status: c.state,
  })),
  acknowledge: (id) => api.acknowledgeCase(id),
};

interface ServerEmergency {
  conversationId: string; specialtyKey: string; patientNameEn: string; patientNameAr: string;
  raisedAt: string; escalatedAt?: string | null; acknowledgedAt?: string | null;
}

export const fromServerEmergency = (e: ServerEmergency): Emergency => ({
  conversationId: e.conversationId, specialtyKey: e.specialtyKey, patientNameEn: e.patientNameEn, patientNameAr: e.patientNameAr,
  raisedAt: e.raisedAt, escalatedAt: e.escalatedAt ?? undefined, acknowledgedAt: e.acknowledgedAt ?? undefined,
});

export const httpEmergencies: EmergencyService = {
  list: async () => (await request<ServerEmergency[]>('/emergencies')).map(fromServerEmergency),
  acknowledge: (id) => request<void>(`/emergencies/${id}/acknowledge`, { method: 'POST' }),
};

/** The backend when VITE_API_BASE_URL is set, otherwise the demo data. */
export const emergencyService: EmergencyService = {
  list: () => (usesServer() ? httpEmergencies : mockEmergencies).list(),
  acknowledge: (id) => (usesServer() ? httpEmergencies : mockEmergencies).acknowledge(id),
};
